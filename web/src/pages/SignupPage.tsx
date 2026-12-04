import { useEffect, useState } from 'react';
import type { FormEvent, ReactNode } from 'react';
import { Link, Navigate, useNavigate, useSearchParams } from 'react-router-dom';
import { api } from '../api/client';
import { ApiError } from '../api/types';
import { useAuth } from '../auth/AuthContext';
import { Header } from '../components/Header';
import { errorMessage, safeRedirect } from '../components/common';
import { formatCountdown } from '../lib/format';

type PhoneStep = 'idle' | 'sent' | 'verified';
type UsernameCheck = 'unknown' | 'checking' | 'available' | 'taken';
type FieldKey = 'name' | 'phone' | 'code' | 'username' | 'password';

// AGENTS.md 입력 규칙
const RULES = {
  name: (v: string) => (v.trim().length >= 2 && v.trim().length <= 20 ? null : '이름은 2~20자로 입력해 주세요.'),
  phone: (v: string) => (/^010\d{8}$/.test(v) ? null : '010으로 시작하는 숫자 11자리를 입력해 주세요.'),
  username: (v: string) =>
    /^[a-z][a-z0-9]{3,19}$/.test(v) ? null : '영문 소문자로 시작하는 4~20자(소문자, 숫자)로 입력해 주세요.',
  password: (v: string) =>
    v.length >= 8 && v.length <= 64 && /[A-Za-z]/.test(v) && /\d/.test(v)
      ? null
      : '영문과 숫자를 포함해 8~64자로 입력해 주세요.',
};

function useNow(active: boolean) {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    if (!active) return;
    setNow(Date.now());
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, [active]);
  return now;
}

export function SignupPage() {
  const { signup, isLoggedIn } = useAuth();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const redirect = safeRedirect(searchParams.get('redirect'));

  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [code, setCode] = useState('');
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');

  const [phoneStep, setPhoneStep] = useState<PhoneStep>('idle');
  const [verificationToken, setVerificationToken] = useState<string | null>(null);
  const [codeExpiresAt, setCodeExpiresAt] = useState(0);
  const [resendAt, setResendAt] = useState(0);
  const [phoneInfo, setPhoneInfo] = useState<string | null>(null);
  const [requesting, setRequesting] = useState(false);
  const [verifying, setVerifying] = useState(false);

  const [usernameCheck, setUsernameCheck] = useState<UsernameCheck>('unknown');
  const [errors, setErrors] = useState<Partial<Record<FieldKey, string>>>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const now = useNow(phoneStep === 'sent' || resendAt > Date.now());
  const resendLeft = Math.max(0, Math.ceil((resendAt - now) / 1000));
  const codeLeft = Math.max(0, Math.ceil((codeExpiresAt - now) / 1000));
  const codeExpired = phoneStep === 'sent' && codeLeft <= 0;

  if (isLoggedIn && !submitting) return <Navigate to={redirect} replace />;

  const setFieldError = (key: FieldKey, msg: string | null) =>
    setErrors((prev) => {
      const next = { ...prev };
      if (msg) next[key] = msg;
      else delete next[key];
      return next;
    });

  const requestCode = async () => {
    const err = RULES.phone(phone);
    setFieldError('phone', err);
    if (err || requesting || resendLeft > 0) return;
    setRequesting(true);
    setPhoneInfo(null);
    try {
      const res = await api.requestPhoneCode(phone);
      const t = Date.now();
      setPhoneStep('sent');
      setCodeExpiresAt(t + res.expiresIn * 1000);
      setResendAt(t + res.resendAfter * 1000);
      setCode('');
      setFieldError('code', null);
      setPhoneInfo(`인증번호를 보냈습니다. ${Math.round(res.expiresIn / 60)}분 안에 입력해 주세요.`);
    } catch (e) {
      if (e instanceof ApiError && e.code === 'RESEND_TOO_SOON') {
        const retryAfter = Number(e.data?.retryAfter);
        if (retryAfter > 0) setResendAt(Date.now() + retryAfter * 1000);
      }
      setFieldError('phone', e instanceof ApiError && e.fields?.phone ? e.fields.phone : errorMessage(e));
    } finally {
      setRequesting(false);
    }
  };

  const verifyCode = async () => {
    if (verifying || codeExpired) return;
    if (!/^\d{6}$/.test(code)) {
      setFieldError('code', '인증번호 6자리를 입력해 주세요.');
      return;
    }
    setVerifying(true);
    try {
      const res = await api.verifyPhoneCode(phone, code);
      setVerificationToken(res.verificationToken);
      setPhoneStep('verified');
      setFieldError('code', null);
      setFieldError('phone', null);
      setPhoneInfo('연락처 인증이 완료되었습니다.');
    } catch (e) {
      let msg = errorMessage(e);
      if (e instanceof ApiError) {
        if (e.code === 'CODE_MISMATCH' && typeof e.data?.remainingAttempts === 'number') {
          msg = `${msg} (남은 시도 ${e.data.remainingAttempts}회)`;
        }
        if (e.code === 'CODE_EXPIRED' || e.code === 'TOO_MANY_ATTEMPTS') {
          // 다시 요청하도록 유도
          setCodeExpiresAt(0);
          msg = `${msg} 인증번호를 다시 받아 주세요.`;
        }
      }
      setFieldError('code', msg);
    } finally {
      setVerifying(false);
    }
  };

  const checkUsername = async () => {
    const err = RULES.username(username);
    setFieldError('username', err);
    if (err || usernameCheck === 'checking') return;
    const checked = username;
    setUsernameCheck('checking');
    try {
      const available = await api.checkUsername(checked);
      setUsernameCheck(available ? 'available' : 'taken');
      setFieldError('username', available ? null : '이미 사용 중인 아이디입니다.');
    } catch (e) {
      setUsernameCheck('unknown');
      setFieldError('username', errorMessage(e));
    }
  };

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (submitting) return;
    const next: Partial<Record<FieldKey, string>> = {};
    const nameErr = RULES.name(name);
    const userErr = RULES.username(username);
    const pwErr = RULES.password(password);
    if (nameErr) next.name = nameErr;
    if (phoneStep !== 'verified' || !verificationToken) next.phone = RULES.phone(phone) ?? '연락처 인증을 완료해 주세요.';
    if (userErr) next.username = userErr;
    else if (usernameCheck === 'taken') next.username = '이미 사용 중인 아이디입니다.';
    if (pwErr) next.password = pwErr;
    setErrors(next);
    setFormError(null);
    if (Object.keys(next).length > 0 || !verificationToken) return;

    setSubmitting(true);
    try {
      await signup({ name: name.trim(), phone, username, password, verificationToken });
      navigate(redirect, { replace: true });
    } catch (err) {
      setSubmitting(false);
      if (err instanceof ApiError) {
        if (err.fields) setErrors((prev) => ({ ...prev, ...(err.fields as Partial<Record<FieldKey, string>>) }));
        if (err.code === 'USERNAME_TAKEN') setUsernameCheck('taken');
        // 인증 토큰 만료(VERIFICATION_EXPIRED)/없음·사용됨(PHONE_NOT_VERIFIED) → 연락처 인증부터 다시
        if (
          err.fields?.verificationToken ||
          err.code === 'VERIFICATION_EXPIRED' ||
          err.code === 'PHONE_NOT_VERIFIED'
        ) {
          setPhoneStep('idle');
          setVerificationToken(null);
          setPhoneInfo(null);
          setFieldError('phone', `${err.message} 연락처 인증을 다시 해 주세요.`);
        }
        if (!err.fields || Object.keys(err.fields).length === 0) setFormError(err.message);
      } else {
        setFormError(errorMessage(err));
      }
    }
  };

  const phoneLocked = phoneStep === 'verified';
  const requestLabel = requesting
    ? '요청 중...'
    : resendLeft > 0
      ? `다시 받기 ${resendLeft}초`
      : phoneStep === 'idle'
        ? '인증번호 받기'
        : '다시 받기';

  return (
    <>
      <Header title="회원가입" />
      <main className="page">
        <h2 className="form-heading">회원가입</h2>
        <p className="muted form-desc">연락처 인증 뒤 아이디와 비밀번호를 정해 주세요.</p>
        <form className="form" onSubmit={onSubmit} noValidate>
          <Field label="이름" error={errors.name}>
            <input
              className="input"
              value={name}
              maxLength={20}
              onChange={(e) => setName(e.target.value)}
              onBlur={() => name && setFieldError('name', RULES.name(name))}
              autoComplete="name"
              placeholder="2~20자"
            />
          </Field>

          <Field label="연락처" error={errors.phone} info={!errors.phone ? phoneInfo : null}>
            <div className="input-row">
              <input
                className="input"
                value={phone}
                inputMode="numeric"
                maxLength={11}
                disabled={phoneLocked}
                onChange={(e) => {
                  setPhone(e.target.value.replace(/\D/g, '').slice(0, 11));
                  // 번호를 바꾸면 기존 인증 진행 상태는 무효
                  if (phoneStep === 'sent') {
                    setPhoneStep('idle');
                    setPhoneInfo(null);
                    setCode('');
                  }
                }}
                autoComplete="tel"
                placeholder="숫자만 11자리 (010...)"
              />
              {!phoneLocked && (
                <button
                  type="button"
                  className="btn btn-outline side-btn"
                  onClick={requestCode}
                  disabled={requesting || resendLeft > 0}
                >
                  {requestLabel}
                </button>
              )}
              {phoneLocked && <span className="verified-tag">인증 완료</span>}
            </div>
          </Field>

          {phoneStep === 'sent' && (
            <Field label="인증번호" error={errors.code} info={codeExpired ? '인증번호가 만료되었습니다. 다시 받아 주세요.' : null}>
              <div className="input-row">
                <div className="input-with-timer">
                  <input
                    className="input"
                    value={code}
                    inputMode="numeric"
                    maxLength={6}
                    onChange={(e) => setCode(e.target.value.replace(/\D/g, '').slice(0, 6))}
                    autoComplete="one-time-code"
                    placeholder="인증번호 6자리"
                  />
                  <span className="timer">{formatCountdown(codeLeft)}</span>
                </div>
                <button
                  type="button"
                  className="btn btn-primary side-btn"
                  onClick={verifyCode}
                  disabled={verifying || codeExpired || code.length !== 6}
                >
                  {verifying ? '확인 중...' : '확인'}
                </button>
              </div>
            </Field>
          )}

          <Field
            label="아이디"
            error={errors.username}
            info={!errors.username && usernameCheck === 'available' ? '사용할 수 있는 아이디입니다.' : null}
          >
            <div className="input-row">
              <input
                className="input"
                value={username}
                maxLength={20}
                onChange={(e) => {
                  setUsername(e.target.value.trim());
                  setUsernameCheck('unknown');
                  setFieldError('username', null);
                }}
                onBlur={() => username && usernameCheck === 'unknown' && checkUsername()}
                autoComplete="username"
                autoCapitalize="none"
                placeholder="영문 소문자, 숫자 4~20자"
              />
              <button
                type="button"
                className="btn btn-outline side-btn"
                onClick={checkUsername}
                disabled={usernameCheck === 'checking' || !username}
              >
                {usernameCheck === 'checking' ? '확인 중...' : '중복 확인'}
              </button>
            </div>
          </Field>

          <Field label="비밀번호" error={errors.password}>
            <input
              className="input"
              type="password"
              value={password}
              maxLength={64}
              onChange={(e) => setPassword(e.target.value)}
              onBlur={() => password && setFieldError('password', RULES.password(password))}
              autoComplete="new-password"
              placeholder="영문, 숫자 포함 8자 이상"
            />
          </Field>

          {formError && (
            <p className="form-error" role="alert">
              {formError}
            </p>
          )}
          <button type="submit" className="btn btn-primary btn-block btn-lg" disabled={submitting}>
            {submitting ? '가입 중...' : '가입하기'}
          </button>
        </form>
        <p className="form-foot">
          이미 회원이신가요?{' '}
          <Link to={`/login?redirect=${encodeURIComponent(redirect)}`} replace>
            로그인
          </Link>
        </p>
      </main>
    </>
  );
}

function Field({
  label,
  error,
  info,
  children,
}: {
  label: string;
  error?: string;
  info?: string | null;
  children: ReactNode;
}) {
  return (
    <div className="field">
      <span className="field-label">{label}</span>
      {children}
      {error ? <p className="field-error">{error}</p> : info ? <p className="field-info">{info}</p> : null}
    </div>
  );
}
