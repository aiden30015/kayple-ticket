import { useEffect, useRef, useState } from 'react';
import { useNavigate, useParams, useSearchParams } from 'react-router-dom';
import { api, newIdempotencyKey } from '../api/client';
import { ApiError } from '../api/types';
import type { TicketDetail } from '../api/types';
import { useAuth } from '../auth/AuthContext';
import { Header } from '../components/Header';
import { ErrorState, Poster, Spinner, StatusBadge, errorMessage, isRetryable, loginPath } from '../components/common';
import { useAsync } from '../components/useAsync';
import { CATEGORY_LABEL, formatKstDateTime, formatPrice } from '../lib/format';

/** 재고/판매 상태가 바뀌었다는 뜻이라 상세를 다시 불러와야 하는 오류 */
const RELOAD_CODES = new Set(['SOLD_OUT', 'NOT_ENOUGH_SEATS', 'NOT_ON_SALE_YET', 'SHOW_NOT_FOUND']);

/** 같은 Idempotency-Key로 다시 보내도 되는 오류 (처리 안 됐거나 처리 중) */
function canRetrySameKey(e: unknown): boolean {
  return isRetryable(e) || (e instanceof ApiError && e.code === 'IN_PROGRESS');
}

export function TicketDetailPage() {
  const { id = '' } = useParams();
  const { data: ticket, error, loading, reload } = useAsync(() => api.getTicket(id), [id]);

  return (
    <>
      <Header title="티켓 상세" />
      {ticket ? (
        <TicketDetailView key={ticket.id} ticket={ticket} reload={reload} reloading={loading} />
      ) : error ? (
        <main className="page">
          <ErrorState error={error} onRetry={reload} />
        </main>
      ) : (
        <main className="page">
          <Spinner />
        </main>
      )}
    </>
  );
}

function TicketDetailView({ ticket, reload, reloading }: { ticket: TicketDetail; reload: () => void; reloading: boolean }) {
  const navigate = useNavigate();
  const { isLoggedIn } = useAuth();
  const [searchParams] = useSearchParams();

  // 로그인 후 복귀 시 쿼리로 선택 상태 복원
  const [showId, setShowId] = useState<string | null>(() => searchParams.get('showId'));
  const [qty, setQty] = useState<number>(() => {
    const n = Number(searchParams.get('qty'));
    return Number.isInteger(n) && n > 0 ? n : 1;
  });
  const [pending, setPending] = useState(false);
  // state는 다음 렌더 전까지 반영되지 않으므로, 같은 틱의 연속 클릭은 ref로 막는다
  const inFlight = useRef(false);
  const [reserveError, setReserveError] = useState<unknown>(null);

  // 같은 선택으로 재시도하는 동안은 같은 키를 쓴다 → 서버가 중복 예약을 막아 준다
  const idemKey = useRef<string | null>(null);

  const show = ticket.shows.find((s) => s.id === showId) ?? null;
  const maxQty = show ? Math.max(1, Math.min(ticket.maxPerOrder, show.remaining)) : ticket.maxPerOrder;

  // 상세가 (재)로드되면 선택을 현재 재고에 맞게 보정
  useEffect(() => {
    if (showId && (!show || show.remaining <= 0)) setShowId(null);
    else if (qty > maxQty) setQty(maxQty);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ticket]);

  // 선택이 바뀌면 새 시도 → 새 키
  useEffect(() => {
    idemKey.current = null;
  }, [showId, qty]);

  const prices = ticket.shows.map((s) => s.price);
  const minP = prices.length ? Math.min(...prices) : ticket.minPrice;
  const maxP = prices.length ? Math.max(...prices) : ticket.minPrice;
  const priceRange = minP === maxP ? formatPrice(minP) : `${formatPrice(minP)} ~ ${formatPrice(maxP)}`;
  const total = show ? show.price * qty : 0;

  const reserve = async () => {
    if (!show || inFlight.current) return;
    if (!isLoggedIn) {
      navigate(loginPath(`/tickets/${ticket.id}?showId=${encodeURIComponent(show.id)}&qty=${qty}`));
      return;
    }
    if (!idemKey.current) idemKey.current = newIdempotencyKey();
    inFlight.current = true;
    setPending(true);
    setReserveError(null);
    try {
      const reservation = await api.createReservation(
        { ticketId: ticket.id, showId: show.id, quantity: qty },
        idemKey.current,
      );
      idemKey.current = null;
      navigate(`/reservations/${reservation.id}/complete`, { replace: true, state: { reservation } });
    } catch (e) {
      setReserveError(e);
      // 처리 안 된 요청(네트워크/503/504/429)만 같은 키로 재시도. 확정된 실패는 다음 시도에 새 키.
      if (!canRetrySameKey(e)) idemKey.current = null;
      if (e instanceof ApiError && RELOAD_CODES.has(e.code)) reload();
      if (e instanceof ApiError && e.status === 401) {
        // refresh까지 실패해 로그아웃된 상태 → 선택 유지한 채 로그인으로
        navigate(loginPath(`/tickets/${ticket.id}?showId=${encodeURIComponent(show.id)}&qty=${qty}`));
      }
    } finally {
      inFlight.current = false;
      setPending(false);
    }
  };

  let buttonLabel = '예약하기';
  let buttonDisabled = pending;
  if (ticket.status === 'SOLD_OUT') {
    buttonLabel = '매진';
    buttonDisabled = true;
  } else if (ticket.status === 'COMING_SOON') {
    buttonLabel = ticket.saleOpensAt ? `오픈 예정 (${formatKstDateTime(ticket.saleOpensAt)})` : '오픈 예정';
    buttonDisabled = true;
  } else if (!show) {
    buttonLabel = '회차를 선택해 주세요';
    buttonDisabled = true;
  } else if (pending) {
    buttonLabel = '예약 중...';
  }

  const canSelect = ticket.status === 'ON_SALE';

  return (
    <>
      <main className="page page-with-bottom">
        <div className="detail-head">
          <Poster url={ticket.posterUrl} title={ticket.title} className="detail-poster" />
          <div className="detail-info">
            <div className="row-meta">
              <span className="category">{ticket.categoryName || CATEGORY_LABEL[ticket.category]}</span>
              <StatusBadge status={ticket.status} />
            </div>
            <h2 className="detail-title">{ticket.title}</h2>
            <p className="muted">{ticket.venue}</p>
            <p className="price">{priceRange}</p>
          </div>
        </div>

        {ticket.description && <div className="desc-box pre-line">{ticket.description}</div>}

        <section className="section">
          <h3 className="sub-title">
            회차 선택 {reloading && <span className="muted small">새로고침 중...</span>}
          </h3>
          {ticket.shows.length === 0 ? (
            <p className="empty">예약 가능한 회차가 없습니다.</p>
          ) : (
            <div className="show-list" role="radiogroup" aria-label="회차 선택">
              {ticket.shows.map((s) => {
                const disabled = !canSelect || s.remaining <= 0 || pending;
                const selected = s.id === showId;
                return (
                  <label key={s.id} className={`show-item ${selected ? 'selected' : ''} ${disabled ? 'disabled' : ''}`}>
                    <input
                      type="radio"
                      name="show"
                      value={s.id}
                      checked={selected}
                      disabled={disabled}
                      onChange={() => {
                        setShowId(s.id);
                        setQty((q) => Math.max(1, Math.min(q, ticket.maxPerOrder, s.remaining)));
                        setReserveError(null);
                      }}
                    />
                    <div className="show-body">
                      <p className="show-time">{formatKstDateTime(s.startsAt)}</p>
                      <p className="muted small">{s.remaining > 0 ? `잔여 ${s.remaining}석` : '매진'}</p>
                    </div>
                    <span className="show-price">{formatPrice(s.price)}</span>
                  </label>
                );
              })}
            </div>
          )}
        </section>

        {canSelect && (
          <section className="section">
            <h3 className="sub-title">매수</h3>
            <div className="stepper-box">
              <span className="muted">한 번에 {ticket.maxPerOrder}매까지</span>
              <div className="stepper">
                <button
                  type="button"
                  className="step-btn"
                  aria-label="매수 줄이기"
                  disabled={qty <= 1 || pending}
                  onClick={() => setQty((q) => Math.max(1, q - 1))}
                >
                  −
                </button>
                <span className="step-value" aria-live="polite">
                  {qty}
                </span>
                <button
                  type="button"
                  className="step-btn"
                  aria-label="매수 늘리기"
                  disabled={qty >= maxQty || pending}
                  onClick={() => setQty((q) => Math.min(maxQty, q + 1))}
                >
                  +
                </button>
              </div>
            </div>
          </section>
        )}

        {ticket.notice && <p className="notice pre-line">{ticket.notice}</p>}
      </main>

      <div className="bottom-bar">
        {reserveError != null && (
          <div className="bottom-error" role="alert">
            <span>{errorMessage(reserveError)}</span>
            {canRetrySameKey(reserveError) && show && (
              <button type="button" className="link-btn" onClick={reserve} disabled={pending}>
                다시 시도
              </button>
            )}
          </div>
        )}
        <div className="bottom-row">
          <div>
            <p className="muted small">총 결제 금액</p>
            <p className="total">{show ? formatPrice(total) : '-'}</p>
          </div>
          <button type="button" className="btn btn-primary bottom-btn" onClick={reserve} disabled={buttonDisabled}>
            {buttonLabel}
          </button>
        </div>
      </div>
    </>
  );
}
