import { Link, useLocation, useParams } from 'react-router-dom';
import { api } from '../api/client';
import type { Reservation } from '../api/types';
import { Header } from '../components/Header';
import { ErrorState, Spinner } from '../components/common';
import { useAsync } from '../components/useAsync';
import { formatKstDateTime, formatPrice } from '../lib/format';

export function ReservationCompletePage() {
  const { id = '' } = useParams();
  const location = useLocation();
  const fromState = (location.state as { reservation?: Reservation } | null)?.reservation;
  const initial = fromState && fromState.id === id ? fromState : undefined;

  // 상세에서 넘어온 경우엔 state를 그대로 쓰고, 새로고침/직접 진입이면 서버에서 조회
  const { data, error, loading, reload } = useAsync(
    () => (initial ? Promise.resolve(initial) : api.getReservation(id)),
    [id],
  );
  const reservation = data ?? initial;

  return (
    <>
      <Header title="예약 완료" />
      <main className="page">
        {reservation ? (
          <>
            <div className="done-head">
              <div className="done-icon" aria-hidden="true">
                <svg width="36" height="36" viewBox="0 0 24 24" fill="none">
                  <path d="M5 12.5l4.5 4.5L19 7.5" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" />
                </svg>
              </div>
              <h2 className="done-title">
                {reservation.status === 'CONFIRMED' ? '예약이 완료되었습니다' : '취소된 예약입니다'}
              </h2>
              <p className="muted">예약 내역은 내 예약에서 다시 볼 수 있습니다.</p>
            </div>
            <dl className="summary-box">
              <dt>예약 번호</dt>
              <dd>{reservation.id}</dd>
              <dt>티켓</dt>
              <dd>{reservation.ticket.title}</dd>
              <dt>일시</dt>
              <dd>{formatKstDateTime(reservation.show.startsAt)}</dd>
              <dt>장소</dt>
              <dd>{reservation.ticket.venue}</dd>
              <dt>매수</dt>
              <dd>{reservation.quantity}매</dd>
              <dt>결제 금액</dt>
              <dd>{formatPrice(reservation.totalPrice)}</dd>
            </dl>
            <div className="btn-pair">
              <Link to="/" className="btn btn-outline btn-lg">
                홈으로
              </Link>
              <Link to="/me/reservations" className="btn btn-primary btn-lg">
                내 예약 보기
              </Link>
            </div>
          </>
        ) : error ? (
          <ErrorState error={error} onRetry={reload} />
        ) : (
          loading && <Spinner />
        )}
      </main>
    </>
  );
}
