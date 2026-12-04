import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../auth/auth_scope.dart';
import 'signup_screen.dart';

/// 로그인 성공 시 `pop(true)` — 호출한 화면(상세 등)이 결과를 받아 흐름을 이어간다.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _pending = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final u = _username.text.trim();
    final p = _password.text;
    if (u.isEmpty || p.isEmpty) {
      setState(() => _error = '아이디와 비밀번호를 입력해 주세요.');
      return;
    }
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      await AuthScope.read(context).login(u, p);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _goSignup() async {
    final nav = Navigator.of(context);
    final ok = await nav.push<bool>(MaterialPageRoute(builder: (_) => const SignupScreen()));
    if (ok == true && mounted) nav.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('로그인')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('로그인하고 티켓을 예약하세요',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          TextField(
            controller: _username,
            decoration: const InputDecoration(labelText: '아이디'),
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enabled: !_pending,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            decoration: const InputDecoration(labelText: '비밀번호'),
            obscureText: true,
            enabled: !_pending,
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _pending ? null : _submit,
            child: _pending
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('로그인'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _pending ? null : _goSignup,
            child: const Text('아직 회원이 아니신가요? 회원가입'),
          ),
        ],
      ),
    );
  }
}
