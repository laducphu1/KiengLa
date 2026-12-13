// Ngày lịch dạng "YYYY-MM-DD"; tính bằng UTC để không lệch vì múi giờ máy chủ.

export const VN_OFFSET_MS = 7 * 60 * 60 * 1000;

export function dateOf(localIso: string): string {
  return localIso.slice(0, 10);
}

function toUtcMs(date: string): number {
  const [y, m, d] = date.split('-').map(Number);
  return Date.UTC(y, m - 1, d);
}

export function daysBetween(from: string, to: string): number {
  return Math.round((toUtcMs(to) - toUtcMs(from)) / 86_400_000);
}

export function addDays(date: string, days: number): string {
  return new Date(toUtcMs(date) + days * 86_400_000).toISOString().slice(0, 10);
}

/** Thời điểm tuyệt đối → giờ Việt Nam "YYYY-MM-DDTHH:mm". */
export function vnLocal(instant: Date): string {
  return new Date(instant.getTime() + VN_OFFSET_MS).toISOString().slice(0, 16);
}

/** "YYYY-MM-DD" → "DD/MM". */
export function shortDate(date: string): string {
  return `${date.slice(8, 10)}/${date.slice(5, 7)}`;
}
