import type { Category, TicketStatus } from '../api/types';

const kstParts = new Intl.DateTimeFormat('ko-KR', {
  timeZone: 'Asia/Seoul',
  year: 'numeric',
  month: 'numeric',
  day: 'numeric',
  weekday: 'short',
  hour: '2-digit',
  minute: '2-digit',
  hourCycle: 'h23',
});

function parts(iso: string) {
  const map: Record<string, string> = {};
  for (const p of kstParts.formatToParts(new Date(iso))) map[p.type] = p.value;
  return map;
}

/** UTC ISO → "12월 5일(토) 18:00" (KST) */
export function formatKstDateTime(iso: string): string {
  const p = parts(iso);
  return `${p.month}월 ${p.day}일(${p.weekday}) ${p.hour}:${p.minute}`;
}

/** UTC ISO → "12월 5일(토)" (KST) */
export function formatKstDate(iso: string): string {
  const p = parts(iso);
  return `${p.month}월 ${p.day}일(${p.weekday})`;
}

/** 0 → "무료", 그 외 "99,000원" */
export function formatPrice(won: number): string {
  if (won === 0) return '무료';
  return `${won.toLocaleString('ko-KR')}원`;
}

/** 최저가 표시: 0 → "무료", 그 외 "99,000원~" */
export function formatMinPrice(won: number): string {
  return won === 0 ? '무료' : `${formatPrice(won)}~`;
}

/** 초 → "02:59" */
export function formatCountdown(seconds: number): string {
  const s = Math.max(0, Math.ceil(seconds));
  return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
}

export const CATEGORY_LABEL: Record<Category, string> = {
  CONCERT: '콘서트',
  MUSICAL: '뮤지컬',
  EXHIBITION: '전시',
  SPORTS: '스포츠',
};

export const STATUS_LABEL: Record<TicketStatus, string> = {
  ON_SALE: '판매중',
  SOLD_OUT: '매진',
  COMING_SOON: '오픈예정',
};
