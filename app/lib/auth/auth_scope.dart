import 'package:flutter/widgets.dart';

import '../api/api_client.dart';
import 'auth_store.dart';

/// AuthStore 를 위젯 트리에 노출. 로그인 상태가 바뀌면 의존 위젯이 다시 빌드된다.
class AuthScope extends InheritedNotifier<AuthStore> {
  const AuthScope({super.key, required AuthStore store, required super.child})
      : super(notifier: store);

  static AuthStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;

  /// 리빌드 구독 없이 읽기 (콜백 안에서 사용).
  static AuthStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AuthScope>()!.notifier!;

  static ApiClient api(BuildContext context) => read(context).api;
}
