import { useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext';

interface Props {
  /** 있으면 뒤로가기 + 제목, 없으면 로고 */
  title?: string;
}

export function Header({ title }: Props) {
  const { isLoggedIn, logout } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [loggingOut, setLoggingOut] = useState(false);

  const goBack = () => {
    // 앱 내 이동 기록이 없으면(직접 진입) 홈으로
    if (location.key === 'default') navigate('/');
    else navigate(-1);
  };

  const onLogout = async () => {
    setLoggingOut(true);
    try {
      await logout();
    } finally {
      setLoggingOut(false);
      navigate('/', { replace: true });
    }
  };

  const here = location.pathname + location.search;
  const onAuthPage = location.pathname === '/login' || location.pathname === '/signup';

  return (
    <header className="header">
      <div className="header-left">
        {title ? (
          <>
            <button type="button" className="icon-btn" onClick={goBack} aria-label="뒤로가기">
              <svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                <path d="M15 5l-7 7 7 7" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" />
              </svg>
            </button>
            <h1 className="header-title">{title}</h1>
          </>
        ) : (
          <Link to="/" className="logo">
            TICKET<span className="logo-dot">.</span>
          </Link>
        )}
      </div>
      <nav className="header-nav">
        <Link to="/me/reservations">내 예약</Link>
        {isLoggedIn ? (
          <button type="button" className="link-btn" onClick={onLogout} disabled={loggingOut}>
            로그아웃
          </button>
        ) : (
          !onAuthPage && <Link to={`/login?redirect=${encodeURIComponent(here)}`}>로그인</Link>
        )}
      </nav>
    </header>
  );
}
