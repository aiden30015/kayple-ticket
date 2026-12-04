import { Link, Navigate } from 'react-router-dom';
import { api } from '../api/client';
import { useAuth } from '../auth/AuthContext';
import { Header } from '../components/Header';
import { ErrorState, Poster, SkeletonList, loginPath } from '../components/common';
import { useAsync } from '../components/useAsync';
import { formatKstDateTime, formatPrice } from '../lib/format';

export function MyReservationsPage() {
  const { isLoggedIn } = useAuth();
  if (!isLoggedIn) return <Navigate to={loginPath('/me/reservations')} replace />;
  return <MyReservationsList />;
}

function MyReservationsList() {
  const { user } = useAuth();
  const { data, error, loading, reload } = useAsync(() => api.getMyReservations(), []);

  return (
    <>
      <Header title="내 예약" />
      <main className="page">
        {user && (
          <p className="greeting">
            <strong>{user.name}</strong> 님의 예약 내역입니다.
          </p>
        )}
        {loading && !data ? (
          <SkeletonList count={3} />
        ) : error && !data ? (
          <ErrorState error={error} onRetry={reload} />
        ) : data && data.length === 0 ? (
          <div className="empty">
            <p>아직 예약한 티켓이 없습니다.</p>
            <Link to="/" className="btn btn-outline btn-sm">
              티켓 둘러보기
            </Link>
          </div>
        ) : (
          <ul className="reservation-list">
            {data?.map((r) => (
              <li key={r.id}>
                <Link to={`/tickets/${r.ticket.id}`} className="reservation-card">
                  <Poster url={r.ticket.posterUrl} title={r.ticket.title} className="row-poster" />
                  <div className="ticket-row-body">
                    <span className={`badge ${r.status === 'CONFIRMED' ? 'badge-confirmed' : 'badge-cancelled'}`}>
                      {r.status === 'CONFIRMED' ? '예약 확정' : '예약 취소'}
                    </span>
                    <p className="card-title">{r.ticket.title}</p>
                    <p className="muted small">{formatKstDateTime(r.show.startsAt)}</p>
                    <p className="muted small">{r.ticket.venue}</p>
                    <p className="price">
                      {r.quantity}매, {formatPrice(r.totalPrice)}
                    </p>
                  </div>
                </Link>
              </li>
            ))}
          </ul>
        )}
      </main>
    </>
  );
}
