# 웹 작업 계약 (퍼블리셔 ↔ API 담당)

## 파일 소유권 (다른 담당의 파일은 수정 금지)
- **API 담당**: `src/api/**`(단, `types.ts`는 수정 금지), `src/auth/**`
- **퍼블리셔**: `src/pages/**`, `src/components/**`, `src/styles/**`, `src/App.tsx`, `src/main.tsx`, `src/index.css`, `index.html`, `src/lib/format.ts`
- 공유 타입: `src/api/types.ts` (고정)

## API 담당이 제공하는 모듈

### `src/api/client.ts`
```ts
export const api: {
  getTickets(params?: { category?: Category; cursor?: string | null; limit?: number }): Promise<TicketPage>;
  getPopular(): Promise<PopularTicket[]>;
  getTicket(id: string): Promise<TicketDetail>;
  requestPhoneCode(phone: string): Promise<{ phone: string; expiresIn: number; resendAfter: number }>;
  verifyPhoneCode(phone: string, code: string): Promise<{ verificationToken: string; expiresIn: number }>;
  checkUsername(username: string): Promise<boolean>; // available
  createReservation(
    input: { ticketId: string; showId: string; quantity: number },
    idempotencyKey: string,
  ): Promise<Reservation>;
  getMyReservations(): Promise<Reservation[]>;
  getReservation(id: string): Promise<Reservation>;
};
export function newIdempotencyKey(): string;
```
- 모든 함수는 실패 시 `ApiError`를 던진다.
- 내부에서 처리: 타임아웃(15초), 503/504/네트워크 오류·429는 GET에 한해 자동 재시도(최대 2회, Retry-After 존중), 401 TOKEN_EXPIRED → 단일 비행 refresh 후 1회 재시도, refresh 실패 시 로그아웃 상태로 전환.
- 예약 POST는 같은 idempotencyKey로 503/504/네트워크 오류/409 IN_PROGRESS 시 자동 재시도(최대 2회). 200(replay)도 성공.

### `src/auth/AuthContext.tsx`
```tsx
export function AuthProvider({ children }): JSX.Element; // localStorage에 토큰/유저 저장
export function useAuth(): {
  user: User | null;
  isLoggedIn: boolean;
  login(username: string, password: string): Promise<void>;
  signup(input: { name: string; phone: string; username: string; password: string; verificationToken: string }): Promise<void>;
  logout(): Promise<void>; // 서버 실패해도 로컬은 로그아웃
};
```

## 퍼블리셔 쪽 규칙
- 라우트: `/` 메인, `/tickets/:id` 상세, `/login`, `/signup`, `/reservations/:id/complete` 예약 완료, `/me/reservations` 내 예약
- 로그인 리다이렉트: 상세에서 비로그인 예약 시 `/login?redirect=/tickets/ID?showId=...&qty=...` 형태로 이동. 상세는 쿼리의 `showId`, `qty`로 선택 상태를 복원. 로그인/가입 성공 시 `redirect`로 `replace` 이동.
- 시각 표시는 KST (`Intl.DateTimeFormat('ko-KR', { timeZone: 'Asia/Seoul', ... })`), 금액은 `toLocaleString('ko-KR') + '원'`, 0원은 `무료`.
