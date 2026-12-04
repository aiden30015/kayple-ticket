import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_exception.dart';
import '../auth/auth_scope.dart';
import '../util/format.dart';
import '../widgets/common.dart';

/// 가입 성공 시 로그인 상태가 되며 `pop(true)`.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  static final _phoneRe = RegExp(r'^010\d{8}$');
  static final _usernameRe = RegExp(r'^[a-z][a-z0-9]{3,19}$');

  Map<String, String> _errors = {};
  String? _info; // 인증 영역 안내 문구

  bool _codeSent = false;
  int _resendLeft = 0;
  int _expireLeft = 0;
  String? _verificationToken; // 있으면 인증 완료 (연락처 잠금)
  String? _checkedUsername; // 중복 확인 통과한 아이디

  bool _sending = false;
  bool _verifying = false;
  bool _checking = false;
  bool _submitting = false;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _username.addListener(() {
      if (_checkedUsername != null && _username.text != _checkedUsername) {
        setState(() => _checkedUsername = null);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_name, _phone, _code, _username, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_resendLeft > 0) _resendLeft--;
        if (_expireLeft > 0) _expireLeft--;
      });
      if (_resendLeft == 0 && _expireLeft == 0) _timer?.cancel();
    });
  }

  void _setError(String field, String? msg) {
    setState(() {
      _errors = {..._errors}..remove(field);
      if (msg != null) _errors[field] = msg;
    });
  }

  // ---------- 인증번호 ----------
  Future<void> _requestCode() async {
    final phone = _phone.text;
    if (!_phoneRe.hasMatch(phone)) {
      _setError('phone', '010으로 시작하는 숫자 11자리를 입력해 주세요.');
      return;
    }
    _setError('phone', null);
    setState(() {
      _sending = true;
      _info = null;
    });
    try {
      final j = await AuthScope.api(context).requestPhoneCode(phone);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _expireLeft = (j['expiresIn'] as num?)?.toInt() ?? 180;
        _resendLeft = (j['resendAfter'] as num?)?.toInt() ?? 30;
        _code.clear();
        _info = '인증번호를 보냈습니다.';
      });
      _startTimer();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'RESEND_TOO_SOON') {
        final sec = (e.data['retryAfter'] as num?)?.toInt() ?? e.retryAfter?.inSeconds ?? 30;
        setState(() => _resendLeft = sec);
        _startTimer();
      }
      _applyFieldErrors(e);
      showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text;
    if (code.length != 6) {
      _setError('code', '인증번호 6자리를 입력해 주세요.');
      return;
    }
    _setError('code', null);
    setState(() => _verifying = true);
    try {
      final token = await AuthScope.api(context).verifyPhone(_phone.text, code);
      if (!mounted) return;
      setState(() {
        _verificationToken = token;
        _expireLeft = 0;
        _info = '연락처 인증이 완료되었습니다.';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      var msg = e.message;
      if (e.code == 'CODE_MISMATCH' && e.data['remainingAttempts'] != null) {
        msg = '$msg (남은 시도 ${e.data['remainingAttempts']}회)';
      }
      if (e.code == 'CODE_EXPIRED' || e.code == 'TOO_MANY_ATTEMPTS') {
        setState(() {
          _codeSent = false;
          _expireLeft = 0;
        });
        msg = '$msg 인증번호를 다시 요청해 주세요.';
      }
      _setError('code', msg);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  // ---------- 아이디 중복 확인 ----------
  Future<void> _checkUsername() async {
    final u = _username.text;
    if (!_usernameRe.hasMatch(u)) {
      _setError('username', '영문 소문자로 시작하는 4~20자(소문자, 숫자)로 입력해 주세요.');
      return;
    }
    setState(() => _checking = true);
    try {
      final ok = await AuthScope.api(context).checkUsername(u);
      if (!mounted) return;
      if (ok) {
        setState(() => _checkedUsername = u);
        _setError('username', null);
      } else {
        _setError('username', '이미 사용 중인 아이디입니다.');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      _applyFieldErrors(e);
      if (e.fields.isEmpty) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  // ---------- 가입 ----------
  Map<String, String> _validate() {
    final e = <String, String>{};
    final name = _name.text.trim();
    if (name.length < 2 || name.length > 20) e['name'] = '이름은 2~20자로 입력해 주세요.';
    if (!_phoneRe.hasMatch(_phone.text)) e['phone'] = '010으로 시작하는 숫자 11자리를 입력해 주세요.';
    if (_verificationToken == null) e['code'] = '연락처 인증을 완료해 주세요.';
    if (!_usernameRe.hasMatch(_username.text)) {
      e['username'] = '영문 소문자로 시작하는 4~20자(소문자, 숫자)로 입력해 주세요.';
    } else if (_checkedUsername != _username.text) {
      e['username'] = '아이디 중복 확인을 해 주세요.';
    }
    final pw = _password.text;
    if (pw.length < 8 ||
        pw.length > 64 ||
        !RegExp(r'[A-Za-z]').hasMatch(pw) ||
        !RegExp(r'\d').hasMatch(pw)) {
      e['password'] = '영문과 숫자를 포함해 8~64자로 입력해 주세요.';
    }
    return e;
  }

  void _applyFieldErrors(ApiException e) {
    if (e.fields.isEmpty) return;
    setState(() => _errors = {..._errors, ...e.fields});
  }

  Future<void> _submit() async {
    final errors = _validate();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    setState(() => _submitting = true);
    final auth = AuthScope.read(context);
    try {
      final session = await auth.api.signup(
        name: _name.text.trim(),
        phone: _phone.text,
        username: _username.text,
        password: _password.text,
        verificationToken: _verificationToken!,
      );
      await auth.setSession(session);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'USERNAME_TAKEN') {
        // 같은 verificationToken 으로 재시도 가능
        setState(() => _checkedUsername = null);
        _setError('username', e.fields['username'] ?? e.message);
      } else if (e.code == 'VERIFICATION_EXPIRED' ||
          e.code == 'PHONE_NOT_VERIFIED') {
        // 인증 토큰 만료 / 없음·사용됨 → 다시 인증
        setState(() {
          _verificationToken = null;
          _codeSent = false;
        });
        _setError('code', e.message);
      } else {
        _applyFieldErrors(e);
        showSnack(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final verified = _verificationToken != null;
    final busy = _submitting;
    return Scaffold(
      appBar: AppBar(title: const Text('회원가입')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _label('이름'),
          TextField(
            controller: _name,
            enabled: !busy,
            decoration: InputDecoration(hintText: '홍길동', errorText: _errors['name']),
          ),
          const SizedBox(height: 16),
          _label('연락처'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _phone,
                enabled: !verified && !busy,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: InputDecoration(hintText: '01012345678', errorText: _errors['phone']),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: verified || _sending || _resendLeft > 0 || busy ? null : _requestCode,
                child: Text(_sending
                    ? '전송 중'
                    : _resendLeft > 0
                        ? '재전송 ${_resendLeft}s'
                        : (_codeSent ? '재전송' : '인증번호 받기')),
              ),
            ),
          ]),
          if (_codeSent && !verified) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    hintText: '인증번호 6자리',
                    errorText: _errors['code'],
                    errorMaxLines: 2,
                    suffixText: _expireLeft > 0 ? formatCountdown(_expireLeft) : '만료',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                child: OutlinedButton(
                  onPressed: _verifying || _expireLeft == 0 ? null : _verify,
                  child: Text(_verifying ? '확인 중' : '확인'),
                ),
              ),
            ]),
          ] else if (!verified && _errors['code'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_errors['code']!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ),
          if (_info != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_info!,
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12)),
            ),
          const SizedBox(height: 16),
          _label('아이디'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _username,
                enabled: !busy,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: '영문 소문자+숫자 4~20자',
                  errorText: _errors['username'],
                  errorMaxLines: 2,
                  helperText: _checkedUsername != null ? '사용 가능한 아이디입니다.' : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: _checking || busy || _checkedUsername != null ? null : _checkUsername,
                child: Text(_checking ? '확인 중' : '중복 확인'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _label('비밀번호'),
          TextField(
            controller: _password,
            enabled: !busy,
            obscureText: true,
            decoration: InputDecoration(
              hintText: '영문+숫자 8~64자',
              errorText: _errors['password'],
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: busy ? null : _submit,
            child: busy
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('가입하기'),
          ),
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      );
}
