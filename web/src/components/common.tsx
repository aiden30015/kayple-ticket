import { ApiError } from '../api/types';
import type { TicketStatus } from '../api/types';
import { STATUS_LABEL } from '../lib/format';

export function errorMessage(e: unknown): string {
  if (e instanceof ApiError && e.message) return e.message;
  return '알 수 없는 오류가 발생했습니다. 잠시 후 다시 시도해 주세요.';
}

/** 처리되지 않은 요청(네트워크/일시 장애)이라 그대로 다시 보내도 되는 오류인지 */
export function isRetryable(e: unknown): boolean {
  return e instanceof ApiError && (e.status === 0 || e.status === 503 || e.status === 504 || e.status === 429);
}

export function Spinner({ label = '불러오는 중...' }: { label?: string }) {
  return (
    <div className="spinner-wrap" role="status" aria-live="polite">
      <span className="spinner" />
      <span className="muted">{label}</span>
    </div>
  );
}

export function ErrorState({ error, onRetry }: { error: unknown; onRetry?: () => void }) {
  return (
    <div className="error-state" role="alert">
      <p>{errorMessage(error)}</p>
      {onRetry && (
        <button type="button" className="btn btn-outline btn-sm" onClick={onRetry}>
          다시 시도
        </button>
      )}
    </div>
  );
}

export function Poster({ url, title, className = '' }: { url: string | null; title: string; className?: string }) {
  if (!url) {
    return (
      <div className={`poster poster-empty ${className}`} aria-label={`${title} 포스터 없음`}>
        <span>{title}</span>
      </div>
    );
  }
  return <img className={`poster ${className}`} src={url} alt={`${title} 포스터`} loading="lazy" />;
}

export function StatusBadge({ status }: { status: TicketStatus }) {
  return <span className={`badge badge-${status.toLowerCase()}`}>{STATUS_LABEL[status]}</span>;
}

export function SkeletonList({ count = 3 }: { count?: number }) {
  return (
    <div aria-hidden="true">
      {Array.from({ length: count }, (_, i) => (
        <div className="skeleton-row" key={i}>
          <div className="skeleton skeleton-thumb" />
          <div className="skeleton-lines">
            <div className="skeleton skeleton-line" style={{ width: '40%' }} />
            <div className="skeleton skeleton-line" style={{ width: '80%' }} />
            <div className="skeleton skeleton-line" style={{ width: '60%' }} />
          </div>
        </div>
      ))}
    </div>
  );
}

/** ?redirect= 값은 앱 내부 경로만 허용 (오픈 리다이렉트 방지) */
export function safeRedirect(value: string | null): string {
  if (value && value.startsWith('/') && !value.startsWith('//')) return value;
  return '/';
}

export function loginPath(redirect: string): string {
  return `/login?redirect=${encodeURIComponent(redirect)}`;
}
