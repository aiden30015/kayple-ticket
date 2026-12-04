import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// 로그인 상태 단일 소스. 토큰/사용자를 shared_preferences 에 보관한다.
class AuthStore extends ChangeNotifier {
  AuthStore(this.api) {
    api.onSessionRefreshed = (s) {
      // refresh 응답에 user가 없을 수 있으므로 기존 user 유지
      final user = s.user.username.isEmpty ? _user : s.user;
      _save(user, s.accessToken, s.refreshToken);
    };
    api.onSessionExpired = () {
      _user = null;
      _clear();
      notifyListeners();
    };
  }

  final ApiClient api;
  static const _kAccess = 'accessToken';
  static const _kRefresh = 'refreshToken';
  static const _kUser = 'user';

  User? _user;
  User? get user => _user;
  bool get isLoggedIn => _user != null && api.accessToken != null;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final a = p.getString(_kAccess);
    final r = p.getString(_kRefresh);
    final u = p.getString(_kUser);
    if (a != null && r != null && u != null) {
      api.accessToken = a;
      api.refreshToken = r;
      _user = User.fromJson(jsonDecode(u) as Map<String, dynamic>);
    }
  }

  Future<void> login(String username, String password) async {
    await setSession(await api.login(username, password));
  }

  Future<void> setSession(AuthSession s) async {
    api.accessToken = s.accessToken;
    api.refreshToken = s.refreshToken;
    _user = s.user;
    await _save(s.user, s.accessToken, s.refreshToken);
    notifyListeners();
  }

  Future<void> logout() async {
    final rt = api.refreshToken;
    api.accessToken = null;
    api.refreshToken = null;
    _user = null;
    await _clear();
    notifyListeners();
    if (rt != null) {
      try {
        await api.logout(rt);
      } catch (_) {
        // 서버 로그아웃 실패해도 로컬 세션은 이미 정리됨
      }
    }
  }

  Future<void> _save(User? user, String access, String refresh) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAccess, access);
    await p.setString(_kRefresh, refresh);
    if (user != null) await p.setString(_kUser, jsonEncode(user.toJson()));
  }

  Future<void> _clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kAccess);
    await p.remove(_kRefresh);
    await p.remove(_kUser);
  }
}
