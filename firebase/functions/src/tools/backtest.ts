// Chạy lại quy tắc trên dữ liệu thời tiết lịch sử của Huế (Open-Meteo Archive).
// Giả định "dự báo đúng như thực tế": mỗi ngày lúc 17:00, 24 giờ tới và 6 ngày tới
// lấy từ số liệu đã xảy ra. Kết quả để người khởi xướng đọc và đánh dấu lời khuyên sai.
//
// Cách chạy: npm run backtest -- 2025-09-01 2026-12-05

import { mkdirSync, writeFileSync } from 'node:fs';

import { addDays } from '../care/dates.js';
import { defaultRules } from '../rules/default_rules.js';
import { evaluate } from '../rules/evaluate.js';
import { archiveUrl, cities, fetchSeries } from '../weather/openmeteo.js';
import type { WeatherSeries } from '../weather/series.js';

const [from = '2025-09-01', to = '2026-12-05'] = process.argv.slice(2);
const city = cities.hue;

const all = await fetchSeries(archiveUrl(city, addDays(from, -7), addDays(to, 7)), 'hue');

/** Cửa sổ như dự báo thật: 7 ngày qua và 7 ngày tới (kể cả hôm nay). */
function windowAt(date: string): WeatherSeries {
  const lo = addDays(date, -7);
  const hi = addDays(date, 6);
  return {
    ...all,
    days: all.days.filter((d) => d.date >= lo && d.date <= hi),
    hours: all.hours.filter((h) => h.time.slice(0, 10) >= lo && h.time.slice(0, 10) <= hi),
  };
}

const rows: string[][] = [];
const byMonth = new Map<string, Record<string, number>>();
for (let date = from; date <= to; date = addDays(date, 1)) {
  const r = evaluate(windowAt(date), defaultRules, `${date}T17:00`);
  const day = all.days.find((d) => d.date === date);
  const ids = r.active.map((a) => a.ruleId);
  const reminded = r.active.filter((a) => a.remind).map((a) => a.ruleId);
  rows.push([
    date,
    String(day?.precipMm ?? ''),
    String(r.summary?.next24hRainMm ?? ''),
    String(r.summary?.next24hTempMaxC ?? ''),
    String(r.summary?.next24hHumidityMinPct ?? ''),
    r.missing ? 'THIẾU' : ids.map((id) => (reminded.includes(id) ? id : `(${id})`)).join(' ') || '-',
    r.active.map((a) => `${a.remind ? '' : '(không nhắc) '}${a.title}: ${a.reason}`).join(' | '),
  ]);
  const m = byMonth.get(date.slice(0, 7)) ?? { days: 0, any: 0, remind: 0 };
  m.days++;
  if (ids.length) m.any++;
  if (reminded.length) m.remind++;
  for (const id of reminded) m[id] = (m[id] ?? 0) + 1;
  byMonth.set(date.slice(0, 7), m);
}

const ruleIds = defaultRules.rules.map((r) => r.id);
const total = [...byMonth.values()].reduce(
  (t, c) => ({ days: t.days + c.days, any: t.any + c.any, remind: t.remind + c.remind }),
  { days: 0, any: 0, remind: 0 },
);
// Chuỗi ngày liền nhau có việc nhắc theo thời tiết dài nhất.
let longest = 0;
let run = 0;
for (const r of rows) {
  run = r[5].split(' ').some((id) => id !== '-' && !id.startsWith('(')) ? run + 1 : 0;
  longest = Math.max(longest, run);
}
const md = [
  `# Chạy lại quy tắc thời tiết v${defaultRules.version} – Huế, ${from} đến ${to}`,
  '',
  'Nguồn: Open-Meteo Archive (tái phân tích, không phải trạm đo). Giả định dự báo đúng như thực tế,',
  'nên đây là mức báo **tối đa** quy tắc có thể đưa ra; dự báo thật sẽ lệch hơn.',
  '',
  `Ngưỡng: ${JSON.stringify(defaultRules.thresholds)}`,
  '',
  `Tổng: ${total.days} ngày; ${total.any} ngày có lời khuyên (hiện trên thẻ thời tiết, ảnh hưởng việc bón);`,
  `${total.remind} ngày có việc nhắc theo thời tiết (có thể gửi thông báo); chuỗi nhắc liền nhau dài nhất ${longest} ngày.`,
  '',
  '## Số ngày theo tháng',
  '',
  'Cột theo quy tắc đếm ngày quy tắc đó **nhắc thành việc**. Ngày "(không nhắc)" vẫn hiện lời khuyên trên thẻ.',
  '',
  `| Tháng | Số ngày | Có lời khuyên | Có việc nhắc | ${ruleIds.join(' | ')} |`,
  `|---|---|---|---|${ruleIds.map(() => '---').join('|')}|`,
  ...[...byMonth].map(([m, c]) => `| ${m} | ${c.days} | ${c.any} | ${c.remind} | ${ruleIds.map((id) => c[id] ?? 0).join(' | ')} |`),
  '',
  '## Từng ngày (chỉ ngày có lời khuyên)',
  '',
  '| Ngày | Mưa trong ngày (mm) | Mưa 24 giờ tới (mm) | Nhiệt độ cao nhất | Độ ẩm thấp nhất | Lời khuyên | Sai? |',
  '|---|---|---|---|---|---|---|',
  ...rows.filter((r) => r[5] !== '-').map((r) => `| ${r[0]} | ${r[1]} | ${r[2]} | ${r[3]} | ${r[4]} | ${r[6]} | |`),
  '',
];
const csv = [
  'date,rain_day_mm,rain_next24h_mm,temp_max_next24h_c,humidity_min_next24h_pct,rules,reasons',
  ...rows.map((r) => r.map((v) => `"${v.replaceAll('"', '""')}"`).join(',')),
].join('\n');

mkdirSync('backtest', { recursive: true });
const base = `backtest/hue-v${defaultRules.version}-${from}-${to}`;
writeFileSync(`${base}.md`, md.join('\n'));
writeFileSync(`${base}.csv`, csv + '\n');
console.log(`Đã ghi ${base}.md và ${base}.csv`);
console.log(total, 'chuỗi nhắc dài nhất', longest);
for (const [m, c] of byMonth) console.log(m, c);
