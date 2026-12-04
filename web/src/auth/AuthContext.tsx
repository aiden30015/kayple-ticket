import { createContext, useContext, useMemo, useSyncExternalStore, type ReactNode } from 'react';
import { authApi } from '../api/client';
import type { User } from '../api/types';
import { getSession, subscribeSession } from './session';

interface SignupInput {
  name: string;
  phone: string;
  username: string;
  password: string;
  verificationToken: string;
}

interface AuthValue {
  user: User | null;
  isLoggedIn: boolean;
  login(username: string, password: string): Promise<void>;
  signup(input: SignupInput): Promise<void>;
  logout(): Promise<void>;
}

const AuthContext = createContext<AuthValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  // 세션 저장소를 구독 → refresh 실패 등으로 client.ts가 세션을 지우면 화면도 즉시 로그아웃 상태가 된다
  const session = useSyncExternalStore(subscribeSession, getSession);

  const value = useMemo<AuthValue>(
    () => ({
      user: session.user,
      isLoggedIn: session.user !== null && session.refreshToken !== null,
      async login(username, password) {
        await authApi.login(username, password);
      },
      async signup(input) {
        await authApi.signup(input);
      },
      async logout() {
        authApi.logout();
      },
    }),
    [session],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth는 AuthProvider 안에서만 사용할 수 있습니다.');
  return ctx;
}
