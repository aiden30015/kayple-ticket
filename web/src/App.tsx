import { BrowserRouter, Link, Route, Routes } from 'react-router-dom';
import { AuthProvider } from './auth/AuthContext';
import { Header } from './components/Header';
import { LoginPage } from './pages/LoginPage';
import { MainPage } from './pages/MainPage';
import { MyReservationsPage } from './pages/MyReservationsPage';
import { ReservationCompletePage } from './pages/ReservationCompletePage';
import { SignupPage } from './pages/SignupPage';
import { TicketDetailPage } from './pages/TicketDetailPage';

function NotFoundPage() {
  return (
    <>
      <Header title="페이지 없음" />
      <main className="page">
        <div className="empty">
          <p>페이지를 찾을 수 없습니다.</p>
          <Link to="/" className="btn btn-outline btn-sm">
            홈으로
          </Link>
        </div>
      </main>
    </>
  );
}

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <div className="app">
          <Routes>
            <Route path="/" element={<MainPage />} />
            <Route path="/tickets/:id" element={<TicketDetailPage />} />
            <Route path="/login" element={<LoginPage />} />
            <Route path="/signup" element={<SignupPage />} />
            <Route path="/reservations/:id/complete" element={<ReservationCompletePage />} />
            <Route path="/me/reservations" element={<MyReservationsPage />} />
            <Route path="*" element={<NotFoundPage />} />
          </Routes>
        </div>
      </AuthProvider>
    </BrowserRouter>
  );
}
