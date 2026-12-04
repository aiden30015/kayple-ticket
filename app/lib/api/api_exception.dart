class ApiException implements Exception {
  final int status; // 0 = network
  final String code;
  final String message;
  final Map<String, String> fields;
  final Map<String, dynamic> data;
  final Duration? retryAfter;

  ApiException({
    required this.status,
    required this.code,
    required this.message,
    this.fields = const {},
    this.data = const {},
    this.retryAfter,
  });

  factory ApiException.network() => ApiException(
        status: 0,
        code: 'NETWORK_ERROR',
        message: '네트워크 연결이 원활하지 않습니다. 잠시 후 다시 시도해 주세요.',
      );

  bool get isNetwork => code == 'NETWORK_ERROR';

  /// 처리되지 않은 요청이라 그대로 다시 보내도 안전한 오류.
  bool get isTransient =>
      isNetwork || status == 503 || status == 504 || status == 429;

  @override
  String toString() => message;
}

/// 어떤 오류든 사용자에게 보여줄 한국어 메시지로.
String errorMessage(Object e) =>
    e is ApiException ? e.message : '알 수 없는 오류가 발생했습니다.';
