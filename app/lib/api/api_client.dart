import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'api_exception.dart';
import 'models.dart';

class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  static const baseUrl = 'https://ticket.recruit.kayple.com';
  static const _timeout = Duration(seconds: 15);
  static const _maxRetries = 2;

  final http.Client _http;

  // ---- 세션 (AuthStore가 주입/구독) ----
  String? accessToken;
  String? refreshToken;

  /// 토큰이 갱신되었을 때 (refresh 성공) 호출.
  void Function(AuthSession session)? onSessionRefreshed;

  /// refresh 실패로 세션이 끝났을 때 호출.
  void Function()? onSessionExpired;

  Future<AuthSession>? _refreshing;

  // =============== 공개 API ===============

  Future<TicketPage> getTickets({String? category, String? cursor, int limit = 10}) async {
    final j = await _get('/v1/tickets', query: {
      if (category != null && category.isNotEmpty) 'category': category,
      'cursor': ?cursor,
      'limit': '$limit',
    });
    return TicketPage.fromJson(j);
  }

  Future<List<TicketSummary>> getPopular() async {
    final j = await _get('/v1/tickets/popular');
    return ((j['items'] as List?) ?? [])
        .map((e) => TicketSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TicketDetail> getTicket(String id) async =>
      TicketDetail.fromJson(await _get('/v1/tickets/${Uri.encodeComponent(id)}'));

  Future<Map<String, dynamic>> requestPhoneCode(String phone) =>
      _post('/v1/auth/phone/request', {'phone': phone});

  Future<String> verifyPhone(String phone, String code) async {
    final j = await _post('/v1/auth/phone/verify', {'phone': phone, 'code': code});
    return j['verificationToken'] as String;
  }

  Future<bool> checkUsername(String username) async {
    final j = await _get('/v1/auth/check-username', query: {'username': username});
    return j['available'] == true;
  }

  Future<AuthSession> signup({
    required String name,
    required String phone,
    required String username,
    required String password,
    required String verificationToken,
  }) async =>
      AuthSession.fromJson(await _post('/v1/auth/signup', {
        'name': name,
        'phone': phone,
        'username': username,
        'password': password,
        'verificationToken': verificationToken,
      }));

  Future<AuthSession> login(String username, String password) async =>
      AuthSession.fromJson(
          await _post('/v1/auth/login', {'username': username, 'password': password}));

  Future<void> logout(String refreshToken) async {
    await _post('/v1/auth/logout', {'refreshToken': refreshToken});
  }

  Future<List<Reservation>> getMyReservations() async {
    final j = await _authed(() => _get('/v1/me/reservations', auth: true));
    return ((j['items'] ?? j['reservations'] ?? j['data']) as List? ?? [])
        .map((e) => Reservation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 예약 생성. 같은 시도는 같은 Idempotency-Key 로 재전송한다.
  Future<Reservation> createReservation({
    required String ticketId,
    required String showId,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final body = {'ticketId': ticketId, 'showId': showId, 'quantity': quantity};
    for (var attempt = 0;; attempt++) {
      try {
        final j = await _authed(() => _send('POST', '/v1/reservations',
            body: body, auth: true, headers: {'Idempotency-Key': idempotencyKey}));
        return Reservation.fromJson(j);
      } on ApiException catch (e) {
        final retryable = e.isNetwork ||
            e.status == 503 ||
            e.status == 504 ||
            e.status == 429 ||
            (e.status == 409 && e.code == 'IN_PROGRESS');
        if (!retryable || attempt >= _maxRetries) rethrow;
        await Future.delayed(_backoff(e, attempt));
      }
    }
  }

  // =============== 내부 ===============

  static String newIdempotencyKey() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    return b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  }

  Duration _backoff(ApiException e, int attempt) {
    final ra = e.retryAfter;
    if (ra != null) return ra > const Duration(seconds: 5) ? const Duration(seconds: 5) : ra;
    return Duration(milliseconds: 500 * (attempt + 1));
  }

  /// GET: 처리 안 된 오류(503/504/429/네트워크)는 자동 재시도.
  Future<Map<String, dynamic>> _get(String path,
      {Map<String, String>? query, bool auth = false}) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await _send('GET', path, query: query, auth: auth);
      } on ApiException catch (e) {
        if (!e.isTransient || attempt >= _maxRetries) rethrow;
        await Future.delayed(_backoff(e, attempt));
      }
    }
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body: body);

  /// 인증 요청: 401 TOKEN_EXPIRED → refresh(single-flight) 후 1회 재시도.
  Future<Map<String, dynamic>> _authed(Future<Map<String, dynamic>> Function() run) async {
    if (accessToken == null) {
      throw ApiException(status: 401, code: 'UNAUTHORIZED', message: '로그인이 필요합니다.');
    }
    final usedToken = accessToken;
    try {
      return await run();
    } on ApiException catch (e) {
      if (e.status != 401 || e.code != 'TOKEN_EXPIRED') rethrow;
      // 다른 요청이 이미 갱신했다면 refresh 없이 새 토큰으로 재시도
      if (accessToken == usedToken) await refreshSession();
      return await run();
    }
  }

  /// 동시에 여러 요청이 만료돼도 refresh 는 한 번만 (refresh 토큰이 교체되므로).
  Future<AuthSession> refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<AuthSession> _doRefresh() async {
    final rt = refreshToken;
    if (rt == null) {
      _expire();
      throw ApiException(status: 401, code: 'SESSION_EXPIRED', message: '로그인이 만료되었습니다. 다시 로그인해 주세요.');
    }
    try {
      final j = await _send('POST', '/v1/auth/refresh', body: {'refreshToken': rt});
      final session = AuthSession.fromJson(j);
      accessToken = session.accessToken;
      refreshToken = session.refreshToken;
      onSessionRefreshed?.call(session);
      return session;
    } on ApiException catch (e) {
      if (e.isTransient) rethrow; // 일시 오류면 세션은 유지
      _expire();
      throw ApiException(
          status: 401, code: e.code, message: '로그인이 만료되었습니다. 다시 로그인해 주세요.');
    }
  }

  void _expire() {
    accessToken = null;
    refreshToken = null;
    onSessionExpired?.call();
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool auth = false,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final h = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (auth && accessToken != null) 'Authorization': 'Bearer $accessToken',
      ...?headers,
    };
    http.Response res;
    try {
      final req = method == 'GET'
          ? _http.get(uri, headers: h)
          : _http.post(uri, headers: h, body: jsonEncode(body ?? const {}));
      res = await req.timeout(_timeout);
    } on TimeoutException {
      throw ApiException.network();
    } catch (_) {
      throw ApiException.network();
    }

    final text = utf8.decode(res.bodyBytes);
    dynamic decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
    }
    final map = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

    if (res.statusCode >= 200 && res.statusCode < 300) return map;

    Duration? retryAfter;
    final raHeader = int.tryParse(res.headers['retry-after'] ?? '');
    if (raHeader != null) {
      retryAfter = Duration(seconds: raHeader);
    } else if (map['retryAfter'] is num) {
      retryAfter = Duration(seconds: (map['retryAfter'] as num).toInt());
    }
    final fields = <String, String>{};
    if (map['fields'] is Map) {
      (map['fields'] as Map).forEach((k, v) => fields['$k'] = '$v');
    }
    throw ApiException(
      status: res.statusCode,
      code: (map['error'] ?? 'HTTP_${res.statusCode}') as String,
      message: (map['message'] as String?) ?? _defaultMessage(res.statusCode),
      fields: fields,
      data: map,
      retryAfter: retryAfter,
    );
  }

  String _defaultMessage(int status) {
    if (status == 503 || status == 504) return '서버가 잠시 응답하지 않습니다. 잠시 후 다시 시도해 주세요.';
    if (status == 429) return '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';
    return '요청을 처리하지 못했습니다. ($status)';
  }
}
