import type { User } from '../api/types';

// 로그인 세션 저장소. access/refresh 토큰과 유저를 메모리에 두고 localStorage에도 저장한다.
// client.ts(토큰 갱신/만료 처리)와 AuthContext(화면 상태)가 이 모듈을 함께 바라본다.

export interface Session {
  user: User | null;
  accessToken: string | null;
  refreshToken: string | null;
}

const KEY = 'kayple.session';
const EMPTY: Session = { user: null, accessToken: null, refreshToken: null };

function load(): Session {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return EMPTY;
    const parsed = JSON.parse(raw) as Partial<Session>;
    return {
      user: parsed.user ?? null,
      accessToken: parsed.accessToken ?? null,
      refreshToken: parsed.refreshToken ?? null,
    };
  } catch {
    return EMPTY;
  }
}

let current: Session = load();
const listeners = new Set<() => void>();

function emit() {
  listeners.forEach((l) => l());
}

function save(next: Session) {
  current = next;
  try {
    if (next.refreshToken) localStorage.setItem(KEY, JSON.stringify(next));
    else localStorage.removeItem(KEY);
  } catch {
    // 저장소 접근 불가(사파리 프라이빗 모드 등) → 메모리만 사용
  }
  emit();
}

/** 매번 같은 객체를 돌려준다(값이 바뀔 때만 새 객체) → useSyncExternalStore 스냅샷으로 사용 가능 */
export function getSession(): Session {
  return current;
}

export function setSession(patch: Partial<Session>) {
  save({ ...current, ...patch });
}

export function clearSession() {
  if (current === EMPTY) return;
  save(EMPTY);
}

export function subscribeSession(listener: () => void): () => void {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

// 다른 탭에서 로그인/로그아웃/토큰 교체가 일어나면 따라간다(교체된 refresh 토큰을 공유하기 위해).
if (typeof window !== 'undefined') {
  window.addEventListener('storage', (e) => {
    if (e.key !== KEY && e.key !== null) return;
    current = load();
    emit();
  });
}
