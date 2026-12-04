import { useCallback, useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api/client';
import type { Category, TicketSummary } from '../api/types';
import { Header } from '../components/Header';
import { ErrorState, Poster, SkeletonList, Spinner, StatusBadge } from '../components/common';
import { useAsync } from '../components/useAsync';
import { CATEGORY_LABEL, formatKstDate, formatMinPrice } from '../lib/format';

const CATEGORIES: (Category | '')[] = ['', 'CONCERT', 'MUSICAL', 'EXHIBITION', 'SPORTS'];
const PAGE_SIZE = 10;

export function MainPage() {
  return (
    <>
      <Header />
      <main className="page">
        <PopularSection />
        <AllTicketsSection />
      </main>
    </>
  );
}

function PopularSection() {
  const { data, error, loading, reload } = useAsync(() => api.getPopular(), []);

  return (
    <section className="section">
      <h2 className="section-title">지금 인기 티켓</h2>
      {loading && !data ? (
        <div className="popular-scroll" aria-hidden="true">
          {[0, 1, 2].map((i) => (
            <div className="popular-card" key={i}>
              <div className="skeleton popular-poster" />
              <div className="skeleton skeleton-line" style={{ width: '80%', marginTop: 10 }} />
            </div>
          ))}
        </div>
      ) : error && !data ? (
        <ErrorState error={error} onRetry={reload} />
      ) : data && data.length === 0 ? (
        <p className="empty">인기 티켓이 없습니다.</p>
      ) : (
        <div className="popular-scroll">
          {data?.map((t) => (
            <Link to={`/tickets/${t.id}`} className="popular-card" key={t.id}>
              <div className="popular-poster-wrap">
                <Poster url={t.posterUrl} title={t.title} className="popular-poster" />
                <span className="rank-badge">{t.rank}</span>
                {t.status !== 'ON_SALE' && (
                  <span className="poster-status">
                    <StatusBadge status={t.status} />
                  </span>
                )}
              </div>
              <p className="card-title">{t.title}</p>
              <p className="muted small ellipsis">{t.venue}</p>
              <p className="price">{formatMinPrice(t.minPrice)}</p>
            </Link>
          ))}
        </div>
      )}
    </section>
  );
}

function AllTicketsSection() {
  const [category, setCategory] = useState<Category | ''>('');
  const [items, setItems] = useState<TicketSummary[]>([]);
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [total, setTotal] = useState<number | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<unknown>(null);
  // 카테고리를 빠르게 바꿨을 때 늦게 온 이전 응답을 버리기 위한 요청 번호
  const reqId = useRef(0);

  const load = useCallback(
    async (cursor: string | null) => {
      const id = ++reqId.current;
      setLoading(true);
      setError(null);
      try {
        const page = await api.getTickets({ category: category || undefined, cursor, limit: PAGE_SIZE });
        if (id !== reqId.current) return;
        setItems((prev) => (cursor ? [...prev, ...page.items] : page.items));
        setNextCursor(page.nextCursor);
        setTotal(page.total);
      } catch (e) {
        if (id !== reqId.current) return;
        setError(e);
      } finally {
        if (id === reqId.current) setLoading(false);
      }
    },
    [category],
  );

  useEffect(() => {
    setItems([]);
    setNextCursor(null);
    setTotal(null);
    load(null);
  }, [load]);

  const firstLoad = items.length === 0;

  return (
    <section className="section">
      <h2 className="section-title">
        전체 티켓{total !== null && <span className="muted small"> {total}개</span>}
      </h2>
      <div className="chips" role="tablist">
        {CATEGORIES.map((c) => (
          <button
            key={c || 'ALL'}
            type="button"
            role="tab"
            aria-selected={category === c}
            className={`chip ${category === c ? 'chip-active' : ''}`}
            onClick={() => setCategory(c)}
          >
            {c ? CATEGORY_LABEL[c] : '전체'}
          </button>
        ))}
      </div>

      {firstLoad && loading && <SkeletonList count={4} />}
      {firstLoad && !loading && !error && total !== null && <p className="empty">등록된 티켓이 없습니다.</p>}

      <ul className="ticket-list">
        {items.map((t) => (
          <li key={t.id}>
            <Link to={`/tickets/${t.id}`} className="ticket-row">
              <Poster url={t.posterUrl} title={t.title} className="row-poster" />
              <div className="ticket-row-body">
                <div className="row-meta">
                  <span className="category">{t.categoryName || CATEGORY_LABEL[t.category]}</span>
                  <StatusBadge status={t.status} />
                </div>
                <p className="card-title">{t.title}</p>
                <p className="muted small">
                  {t.venue}
                  {t.nextShowAt && `, ${formatKstDate(t.nextShowAt)}부터`}
                </p>
                <p className="price">{formatMinPrice(t.minPrice)}</p>
              </div>
            </Link>
          </li>
        ))}
      </ul>

      {error ? (
        <ErrorState error={error} onRetry={() => load(firstLoad ? null : nextCursor)} />
      ) : !firstLoad && loading ? (
        <Spinner />
      ) : (
        nextCursor && (
          <button type="button" className="btn btn-outline btn-block" onClick={() => load(nextCursor)} disabled={loading}>
            더보기
          </button>
        )
      )}
    </section>
  );
}
