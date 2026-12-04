import { clearSession, getSession, setSession } from '../auth/session';
import {
  ApiError,
  type Category,
  type PopularTicket,
  type Reservation,
  type TicketDetail,
  type TicketPage,
  type User,
} from './types';

const BASE_URL = 'https://ticket.recruit.kayple.com';
const TIMEOUT_MS = 15_000;
const MAX_RETRIES = 2;
const MAX_RETRY_AFTER_MS = 5_000;

const NETWORK_MESSAGE = '네트워크 연결을 확인해 주세요.';
const TIMEOUT_MESSAGE = '서버 응답이 늦어지고 있어요. 잠시 후 다시 시도해 주세요.';
const FALLBACK_MESSAGE = '일시적인 오류가 발생했어요. 잠시 후 다시 시도해 주세요.';

type Method = 'GET' | 'POST';

interface RequestOptions {
  body?: unknown;
  /** true면 Authorization 헤더를 붙이고 401 처리(refresh/세션 종료)를 한다 */
  auth?: boolean;
  headers?: Record<string, string>;
  /** 재시도할 에러면 대기 시간(ms), 아니면 null */
  retryDelay?: (error: ApiError, attempt: number) => number | null;
}

const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

/** fetch 1회. 2xx면 본문, 아니면 ApiError를 던진다. 네트워크 오류/타임아웃은 status 0. */
async function send<T>(
  method: Method,
  path: string,
  body: unknown,
  headers: Record<string, string>,
): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  let res: Response;
  try {
    res = await fetch(BASE_URL + path, {
      method,
      headers: {
        Accept: 'application/json',
        ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
        ...headers,
      },
      body: body !== undefined ? JSON.stringify(body) : undefined,
      signal: controller.signal,
    });
  } catch {
    const timedOut = controller.signal.aborted;
    throw new ApiError(0, 'NETWORK_ERROR', timedOut ? TIMEOUT_MESSAGE : NETWORK_MESSAGE);
  } finally {
    clearTimeout(timer);
  }

  let data: Record<string, unknown> | undefined;
  try {
    const text = await res.text();
    data = text ? (JSON.parse(text) as Record<string, unknown>) : undefined;
  } catch {
    // 게이트웨이 HTML 에러 페이지 등 JSON이 아닌 본문
    data = undefined;
  }

  if (res.ok) return data as T;

  const body2: Record<string, unknown> = { ...(data ?? {}) };
  // 429 RATE_LIMITED는 Retry-After 헤더로만 대기 시간이 올 수 있어 data.retryAfter로 채워 둔다
  const retryAfterHeader = Number(res.headers.get('Retry-After'));
  if (body2.retryAfter === undefined && Number.isFinite(retryAfterHeader) && retryAfterHeader > 0) {
    body2.retryAfter = retryAfterHeader;
  }
  throw new ApiError(
    res.status,
    typeof data?.error === 'string' ? data.error : `HTTP_${res.status}`,
    typeof data?.message === 'string' ? data.message : FALLBACK_MESSAGE,
    data?.fields as Record<string, string> | undefined,
    body2,
  );
}

// ---- 토큰 갱신 (single-flight) ----

let refreshPromise: Promise<void> | null = null;

/** 동시에 여러 요청이 TOKEN_EXPIRED를 받아도 refresh는 한 번만 호출한다(서버가 refresh 토큰을 교체하므로). */
function refreshTokens(): Promise<void> {
  if (!refreshPromise) {
    refreshPromise = doRefresh().finally(() => {
      refreshPromise = null;
    });
  }
  return refreshPromise;
}

async function doRefresh(): Promise<void> {
  const refreshToken = getSession().refreshToken;
  if (!refreshToken) {
    clearSession();
    throw new ApiError(401, 'UNAUTHORIZED', '다시 로그인해 주세요.');
  }
  try {
    const res = await withRetry(
      () =>
        send<{ accessToken: string; refreshToken: string }>(
          'POST',
          '/v1/auth/refresh',
          { refreshToken },
          {},
        ),
      transientDelay,
    );
    setSession({ accessToken: res.accessToken, refreshToken: res.refreshToken });
  } catch (e) {
    // 네트워크/서버 일시 오류면 세션은 유지하고, refresh 토큰 자체가 거부된 경우만 로그아웃
    if (e instanceof ApiError && (e.status === 401 || e.status === 400)) clearSession();
    throw e;
  }
}

const SESSION_END_CODES = new Set(['INVALID_TOKEN', 'UNAUTHORIZED', 'TOKEN_EXPIRED']);

async function sendAuthed<T>(method: Method, path: string, opts: RequestOptions): Promise<T> {
  const headers = { ...opts.headers };
  if (!opts.auth) return send<T>(method, path, opts.body, headers);

  const usedToken = getSession().accessToken;
  try {
    return await send<T>(method, path, opts.body, withToken(headers, usedToken));
  } catch (e) {
    if (!(e instanceof ApiError) || e.status !== 401) throw e;
    const latest = getSession().accessToken;
    if (e.code === 'TOKEN_EXPIRED') {
      // 다른 요청이 이미 갱신했다면 새 토큰으로 바로 재시도
      if (latest === usedToken) await refreshTokens();
    } else if (!(e.code === 'INVALID_TOKEN' && latest && latest !== usedToken)) {
      if (SESSION_END_CODES.has(e.code)) clearSession();
      throw e;
    }
  }

  // 갱신된 토큰으로 원 요청 1회 재시도
  try {
    return await send<T>(method, path, opts.body, withToken(headers, getSession().accessToken));
  } catch (e) {
    if (e instanceof ApiError && e.status === 401 && SESSION_END_CODES.has(e.code)) clearSession();
    throw e;
  }
}

function withToken(headers: Record<string, string>, token: string | null) {
  return token ? { ...headers, Authorization: `Bearer ${token}` } : headers;
}

async function withRetry<T>(
  run: () => Promise<T>,
  retryDelay?: (error: ApiError, attempt: number) => number | null,
): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    try {
      return await run();
    } catch (e) {
      if (!(e instanceof ApiError) || !retryDelay || attempt >= MAX_RETRIES) throw e;
      const delay = retryDelay(e, attempt);
      if (delay === null) throw e;
      await sleep(delay);
    }
  }
}

function request<T>(method: Method, path: string, opts: RequestOptions = {}): Promise<T> {
  return withRetry(() => sendAuthed<T>(method, path, opts), opts.retryDelay);
}

// ---- 재시도 정책 ----

function retryAfterMs(e: ApiError): number {
  const sec = Number(e.data?.retryAfter);
  return Math.min(Number.isFinite(sec) && sec > 0 ? sec * 1000 : 1000, MAX_RETRY_AFTER_MS);
}

/** 서버가 처리하지 않은 요청(503/504/네트워크/429)만 재시도 */
function transientDelay(e: ApiError, attempt: number): number | null {
  if (e.status === 429) return retryAfterMs(e);
  if (e.status === 0 || e.status === 502 || e.status === 503 || e.status === 504) {
    return 500 * 2 ** attempt; // 0.5s, 1s
  }
  return null;
}

/** 예약: 같은 Idempotency-Key로 재시도하므로 중복 예약 위험 없음 */
function reservationDelay(e: ApiError, attempt: number): number | null {
  if (e.status === 409 && e.code === 'IN_PROGRESS') return 1000;
  if (e.status === 429) return retryAfterMs(e);
  if (e.status === 0 || e.status === 503 || e.status === 504) return 1000 * (attempt + 1);
  return null;
}

const get = <T>(path: string, auth = false) =>
  request<T>('GET', path, { auth, retryDelay: transientDelay });

// ---- 공개 API ----

export const api = {
  getTickets(params: { category?: Category; cursor?: string | null; limit?: number } = {}) {
    const q = new URLSearchParams();
    if (params.category) q.set('category', params.category);
    if (params.cursor) q.set('cursor', params.cursor);
    if (params.limit !== undefined) q.set('limit', String(params.limit));
    const qs = q.toString();
    return get<TicketPage>(`/v1/tickets${qs ? `?${qs}` : ''}`);
  },

  async getPopular(): Promise<PopularTicket[]> {
    return (await get<{ items: PopularTicket[] }>('/v1/tickets/popular')).items;
  },

  getTicket(id: string) {
    return get<TicketDetail>(`/v1/tickets/${encodeURIComponent(id)}`);
  },

  requestPhoneCode(phone: string) {
    return request<{ phone: string; expiresIn: number; resendAfter: number }>(
      'POST',
      '/v1/auth/phone/request',
      { body: { phone } },
    );
  },

  verifyPhoneCode(phone: string, code: string) {
    return request<{ verificationToken: string; expiresIn: number }>(
      'POST',
      '/v1/auth/phone/verify',
      { body: { phone, code } },
    );
  },

  async checkUsername(username: string): Promise<boolean> {
    const res = await get<{ available: boolean }>(
      `/v1/auth/check-username?username=${encodeURIComponent(username)}`,
    );
    return res.available;
  },

  /** 201(신규) / 200(같은 키 재요청 replay) 모두 성공 */
  createReservation(
    input: { ticketId: string; showId: string; quantity: number },
    idempotencyKey: string,
  ) {
    return request<Reservation>('POST', '/v1/reservations', {
      auth: true,
      body: input,
      headers: { 'Idempotency-Key': idempotencyKey },
      retryDelay: reservationDelay,
    });
  },

  async getMyReservations(): Promise<Reservation[]> {
    return (await get<{ items: Reservation[] }>('/v1/me/reservations', true)).items;
  },

  getReservation(id: string) {
    return get<Reservation>(`/v1/reservations/${encodeURIComponent(id)}`, true);
  },
};

export function newIdempotencyKey(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  // randomUUID는 https/localhost에서만 제공 → 대체 생성
  const bytes = new Uint8Array(16);
  if (typeof crypto !== 'undefined' && typeof crypto.getRandomValues === 'function') {
    crypto.getRandomValues(bytes);
  } else {
    for (let i = 0; i < 16; i++) bytes[i] = Math.floor(Math.random() * 256);
  }
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

// ---- 인증 (AuthContext 전용) ----

interface AuthResponse {
  user: User;
  accessToken: string;
  refreshToken: string;
}

function saveAuth(res: AuthResponse) {
  setSession({ user: res.user, accessToken: res.accessToken, refreshToken: res.refreshToken });
}

export const authApi = {
  async login(username: string, password: string): Promise<User> {
    const res = await request<AuthResponse>('POST', '/v1/auth/login', {
      body: { username, password },
    });
    saveAuth(res);
    return res.user;
  },

  async signup(input: {
    name: string;
    phone: string;
    username: string;
    password: string;
    verificationToken: string;
  }): Promise<User> {
    const res = await request<AuthResponse>('POST', '/v1/auth/signup', { body: input });
    saveAuth(res);
    return res.user;
  },

  /** 로컬 세션은 즉시 지우고, 서버 로그아웃은 실패해도 무시한다 */
  logout(): void {
    const refreshToken = getSession().refreshToken;
    clearSession();
    if (refreshToken) {
      send('POST', '/v1/auth/logout', { refreshToken }, {}).catch(() => {});
    }
  },

  getMe() {
    return get<User>('/v1/me', true);
  },
};
