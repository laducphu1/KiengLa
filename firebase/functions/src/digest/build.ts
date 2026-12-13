// Dựng bản tin hằng ngày cho một người dùng: việc theo thời tiết (theo vùng) và
// việc bón phân đến hạn. Hàm thuần, có test; phần đọc/ghi Firestore nằm ở index.ts.

import { dueGroups } from '../care/due.js';
import { type Area, areaOf, LocationResolver } from '../care/location.js';
import type { CareData } from '../care/model.js';
import type { WeatherAdvice } from '../rules/types.js';

export interface DigestItem {
  kind: 'weather' | 'fertilize';
  areaKey: string;
  areaTitle: string;
  text: string;
  /** Lý do ngắn (FR4.7); với việc theo lịch là số cây và mức quá hạn. */
  reason: string;
  plantIds: string[];
  /** Quy tắc nguồn, để đo và xem lại lời khuyên sai (M4 "Xong khi"). */
  ruleId?: string;
  ruleVersion?: number;
}

export interface Digest {
  date: string;
  weatherMissing: boolean;
  ruleVersion: number | null;
  items: DigestItem[];
  /** Ghi chú cho phần bón phân, ví dụ "Hoãn bón phân: dự báo mưa 45 mm". */
  fertilizeNote: string | null;
}

/** Các chỗ có cây đang nuôi, kèm ID cây, theo thứ tự xuất hiện. */
function aliveAreas(data: CareData): { area: Area; plantIds: string[] }[] {
  const resolver = new LocationResolver(data.spaces, data.shelves);
  const map = new Map<string, { area: Area; plantIds: string[] }>();
  for (const p of data.plants) {
    if (p.status !== 'alive') continue;
    const area = areaOf(resolver.resolve(p));
    if (area.condition === null) continue; // cây chưa đặt chỗ không có điều kiện thời tiết
    const entry = map.get(area.key) ?? { area, plantIds: [] };
    entry.plantIds.push(p.id);
    map.set(area.key, entry);
  }
  return [...map.values()].sort((a, b) => (a.area.title < b.area.title ? -1 : a.area.title > b.area.title ? 1 : 0));
}

export function buildDigest(data: CareData, advice: WeatherAdvice, today: string): Digest {
  const items: DigestItem[] = [];
  const areas = aliveAreas(data);

  for (const a of advice.active) {
    if (a.remind === false) continue; // đang trong đợt nhưng hôm nay không nhắc
    for (const { area, plantIds } of areas) {
      const text = a.advice[area.condition!];
      if (!text) continue;
      items.push({
        kind: 'weather',
        areaKey: area.key,
        areaTitle: area.title,
        text,
        reason: a.reason,
        plantIds,
        ruleId: a.ruleId,
        ruleVersion: a.ruleVersion,
      });
    }
  }

  const fertilizeRule = advice.active.find((a) => a.fertilize);
  const fertilizeNote = fertilizeRule?.fertilize
    ? `${fertilizeRule.fertilize.text}: ${fertilizeRule.reason.charAt(0).toLowerCase()}${fertilizeRule.reason.slice(1)}`
    : null;

  for (const g of dueGroups(data, today)) {
    const overdue = Math.max(0, ...g.tasks.map((t) => t.daysOverdue));
    items.push({
      kind: 'fertilize',
      areaKey: g.area.key,
      areaTitle: g.area.title,
      text: `Bón phân ${g.tasks.length} cây`,
      reason: overdue > 0 ? `quá hạn đến ${overdue} ngày` : 'đến hạn hôm nay',
      plantIds: g.tasks.map((t) => t.plantId),
    });
  }

  return {
    date: today,
    weatherMissing: advice.missing,
    ruleVersion: advice.missing ? null : advice.ruleVersion,
    items,
    fertilizeNote: items.some((i) => i.kind === 'fertilize') ? fertilizeNote : null,
  };
}

/** Bản tin rỗng thì không gửi (FR4.4). Thiếu thời tiết mà không có việc theo lịch cũng không gửi. */
export function shouldSend(d: Digest): boolean {
  return d.items.length > 0;
}

/** Nội dung thông báo đẩy: tiêu đề và tối đa 3 dòng việc. */
export function notificationText(d: Digest): { title: string; body: string } {
  const lines = d.items.slice(0, 3).map((i) =>
    i.kind === 'weather' ? `${i.areaTitle}: ${lowerFirst(i.text)}` : `${i.text} (${i.areaTitle})`);
  if (d.items.length > 3) lines.push(`và ${d.items.length - 3} việc khác`);
  if (d.weatherMissing) lines.push('Chưa có dữ liệu thời tiết hôm nay');
  return { title: `Hôm nay có ${d.items.length} việc`, body: lines.join('\n') };
}

function lowerFirst(s: string): string {
  return s.charAt(0).toLowerCase() + s.slice(1);
}
