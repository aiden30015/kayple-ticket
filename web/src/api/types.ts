// 서버 응답 타입. 웹 퍼블리셔와 API 담당이 공유하는 계약이므로 임의로 바꾸지 않는다.

export type Category = 'CONCERT' | 'MUSICAL' | 'EXHIBITION' | 'SPORTS';
export type TicketStatus = 'ON_SALE' | 'SOLD_OUT' | 'COMING_SOON';

export interface TicketSummary {
  id: string;
  title: string;
  category: Category;
  categoryName: string;
  venue: string;
  posterUrl: string | null;
  minPrice: number;
  status: TicketStatus;
  remaining: number;
  nextShowAt: string | null; // UTC ISO
}

export interface PopularTicket extends TicketSummary {
  rank: number;
}

export interface TicketPage {
  items: TicketSummary[];
  nextCursor: string | null;
  total: number;
}

export interface Show {
  id: string;
  startsAt: string; // UTC ISO
  price: number;
  remaining: number;
}

export interface TicketDetail extends TicketSummary {
  description: string;
  notice: string;
  maxPerOrder: number;
  saleOpensAt: string | null;
  shows: Show[];
}

export interface User {
  id: string;
  username: string;
  name: string;
  phone: string;
  createdAt: string;
}

export interface Reservation {
  id: string;
  status: 'CONFIRMED' | 'CANCELLED';
  quantity: number;
  unitPrice: number;
  totalPrice: number;
  createdAt: string;
  cancelledAt: string | null;
  ticket: {
    id: string;
    title: string;
    category: Category;
    venue: string;
    posterUrl: string | null;
  };
  show: { id: string; startsAt: string };
}

/** 모든 API 실패는 이 에러로 던진다. message는 화면에 그대로 보여 줄 수 있는 한국어. */
export class ApiError extends Error {
  status: number; // HTTP 상태. 네트워크 오류/타임아웃은 0
  code: string; // 서버 error 코드. 네트워크 오류는 'NETWORK_ERROR'
  fields?: Record<string, string>;
  data?: Record<string, unknown>; // remaining, saleOpensAt, retryAfter, remainingAttempts 등 원본 본문
  constructor(
    status: number,
    code: string,
    message: string,
    fields?: Record<string, string>,
    data?: Record<string, unknown>,
  ) {
    super(message);
    this.status = status;
    this.code = code;
    this.fields = fields;
    this.data = data;
  }
}
