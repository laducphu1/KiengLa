import assert from 'node:assert/strict';
import { test } from 'node:test';

import { addDays } from '../care/dates.js';
import type { WeatherSeries } from '../weather/series.js';
import { defaultRules } from './default_rules.js';
import { evaluate } from './evaluate.js';

const TODAY = '2026-12-12';
const NOW = `${TODAY}T17:00`;

/**
 * Chuỗi giả lập: [daily] là mưa (mm/ngày) từ 7 ngày trước đến 6 ngày tới (14 phần tử,
 * phần tử thứ 7 là hôm nay). Mưa trong ngày chia đều theo giờ.
 */
function series(daily: number[], opts: { tempC?: number; humidity?: number } = {}): WeatherSeries {
  const start = addDays(TODAY, -7);
  const days = daily.map((mm, i) => ({ date: addDays(start, i), precipMm: mm, tempMaxC: opts.tempC ?? 28, tempMinC: 22 }));
  const hours = days.flatMap((d) =>
    Array.from({ length: 24 }, (_, h) => ({
      time: `${d.date}T${String(h).padStart(2, '0')}:00`,
      precipMm: d.precipMm / 24,
      tempC: opts.tempC ?? 28,
      humidityPct: opts.humidity ?? 85,
    })));
  return { city: 'hue', fetchedAt: '2026-12-12T09:00:00Z', days, hours };
}

const ids = (s: WeatherSeries | null) => evaluate(s, defaultRules, NOW).active.map((a) => a.ruleId);
//                   -7 -6 -5 -4 -3 -2 -1  0 +1 +2 +3 +4 +5 +6
const dry = /*    */ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

test('trời khô, mát: không có lời khuyên', () => {
  const r = evaluate(series(dry), defaultRules, NOW);
  assert.equal(r.missing, false);
  assert.deepEqual(r.active, []);
  assert.equal(r.summary?.next24hRainMm, 0);
});

test('mưa lớn trong 24 giờ tới (7 giờ hôm nay + 17 giờ ngày mai)', () => {
  //                   hôm nay 48 mm (2 mm/giờ), ngày mai 48 mm
  const r = evaluate(series([0, 0, 0, 0, 0, 0, 0, 48, 48, 0, 0, 0, 0, 0]), defaultRules, NOW);
  const heavy = r.active.find((a) => a.ruleId === 'heavy_rain');
  assert.ok(heavy);
  assert.equal(heavy.reason, 'Dự báo mưa 48 mm trong 24 giờ tới');
  assert.equal(heavy.fertilize?.action, 'postpone');
  assert.equal(heavy.advice.indoor, undefined, 'trong nhà: không đổi');
});

test('mưa 24 giờ tới dưới ngưỡng thì không phải mưa lớn', () => {
  assert.ok(!ids(series([0, 0, 0, 0, 0, 0, 0, 20, 20, 0, 0, 0, 0, 0])).includes('heavy_rain'));
});

test('mưa kéo dài: đợt đang diễn ra từ hôm kia, tính cả dự báo', () => {
  const r = evaluate(series([0, 0, 0, 0, 0, 10, 10, 10, 10, 0, 0, 0, 0, 0]), defaultRules, NOW);
  const long = r.active.find((a) => a.ruleId === 'long_rain');
  assert.ok(long);
  assert.equal(long.reason, 'Mưa 4 ngày liên tiếp, 10/12 đến 13/12');
  assert.equal(r.summary?.rainDaysAhead, 2);
});

test('mưa kéo dài sắp tới: hôm nay khô, từ mai mưa 3 ngày', () => {
  assert.ok(ids(series([0, 0, 0, 0, 0, 0, 0, 0, 10, 10, 10, 0, 0, 0])).includes('long_rain'));
});

test('mưa 2 ngày chưa phải mưa kéo dài', () => {
  assert.ok(!ids(series([0, 0, 0, 0, 0, 0, 10, 10, 0, 0, 0, 0, 0, 0])).includes('long_rain'));
});

test('đợt mưa chạm cuối dự báo ghi "ít nhất"', () => {
  const r = evaluate(series([0, 0, 0, 0, 0, 0, 0, 10, 10, 10, 10, 10, 10, 10]), defaultRules, NOW);
  assert.match(r.active.find((a) => a.ruleId === 'long_rain')!.reason, /đến ít nhất 18\/12$/);
});

test('vừa hết đợt mưa dài: kết thúc hôm qua hoặc hôm kia, hôm nay khô', () => {
  assert.ok(ids(series([0, 0, 0, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0])).includes('after_long_rain'));
  assert.ok(ids(series([0, 0, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0, 0])).includes('after_long_rain'));
  // Hết từ 3 ngày trước: không còn nhắc.
  assert.ok(!ids(series([0, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0])).includes('after_long_rain'));
  // Hôm nay vẫn mưa: chưa hết.
  assert.ok(!ids(series([0, 0, 0, 10, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0])).includes('after_long_rain'));
});

test('nắng nóng, khô: cần cả nhiệt độ cao và độ ẩm thấp', () => {
  const hot = evaluate(series(dry, { tempC: 37, humidity: 45 }), defaultRules, NOW);
  assert.equal(hot.active[0]?.ruleId, 'heat_dry');
  assert.equal(hot.active[0]?.reason, 'Dự báo 37°C, độ ẩm thấp nhất 45%');
  assert.deepEqual(ids(series(dry, { tempC: 37, humidity: 80 })), [], 'nóng ẩm không phải gió Lào');
  assert.deepEqual(ids(series(dry, { tempC: 33, humidity: 40 })), []);
});

test('v2: ngày mưa tính từ 10 mm, mưa lất phất 6 mm/ngày không thành đợt mưa', () => {
  assert.ok(!ids(series([0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 0, 0, 0, 0])).includes('long_rain'));
});

const remindOf = (s: WeatherSeries, id: string) => evaluate(s, defaultRules, NOW).active.find((a) => a.ruleId === id)?.remind;

test('mưa kéo dài: nhắc hôm trước đợt mưa rồi cứ 3 ngày một lần; ngày khác vẫn hiện, vẫn hoãn bón', () => {
  //                         -7 -6 -5 -4 -3 -2 -1  0 +1 +2 +3 +4 +5 +6
  const rainFrom = (start: number) =>
    series(Array.from({ length: 14 }, (_, i) => (i - 7 >= start && i - 7 <= start + 5 ? 20 : 0)));
  assert.equal(remindOf(rainFrom(1), 'long_rain'), true, 'mai bắt đầu mưa');
  assert.equal(remindOf(rainFrom(0), 'long_rain'), false, 'ngày đầu (đã nhắc hôm qua)');
  assert.equal(remindOf(rainFrom(-1), 'long_rain'), false);
  assert.equal(remindOf(rainFrom(-2), 'long_rain'), true, 'ngày thứ 3');
  assert.equal(remindOf(rainFrom(-5), 'long_rain'), true, 'ngày thứ 6');
  const quiet = evaluate(rainFrom(0), defaultRules, NOW).active.find((a) => a.ruleId === 'long_rain');
  assert.equal(quiet?.fertilize?.action, 'postpone');
});

test('vừa hết mưa dài: chỉ nhắc ngày khô đầu tiên', () => {
  assert.equal(remindOf(series([0, 0, 0, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0]), 'after_long_rain'), true);
  assert.equal(remindOf(series([0, 0, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0, 0]), 'after_long_rain'), false);
});

test('nắng nóng: nhắc ngày đầu đợt rồi cứ 3 ngày một lần', () => {
  const hotDays = (n: number) => {
    const s = series(dry, { humidity: 85 });
    const hot = new Set(Array.from({ length: n }, (_, k) => addDays(TODAY, -k)));
    for (const h of s.hours) {
      if (hot.has(h.time.slice(0, 10)) || h.time >= addDays(TODAY, 1)) Object.assign(h, { tempC: 37, humidityPct: 45 });
    }
    return s;
  };
  assert.equal(remindOf(hotDays(0), 'heat_dry'), true, 'ngày đầu: hôm nay chưa nóng, mai nóng');
  assert.equal(remindOf(hotDays(1), 'heat_dry'), false);
  assert.equal(remindOf(hotDays(2), 'heat_dry'), false);
  assert.equal(remindOf(hotDays(3), 'heat_dry'), true);
});

test('bộ quy tắc v1 (không có repeatEveryDays) nhắc mỗi ngày', () => {
  const v1 = { ...defaultRules, version: 1, thresholds: { ...defaultRules.thresholds, repeatEveryDays: undefined } };
  const r = evaluate(series([0, 0, 0, 0, 0, 0, 20, 20, 20, 0, 0, 0, 0, 0]), v1, NOW);
  assert.equal(r.active.find((a) => a.ruleId === 'long_rain')?.remind, true);
});

test('thiếu dữ liệu: không có chuỗi hoặc không đủ 18 giờ dự báo tới', () => {
  assert.equal(evaluate(null, defaultRules, NOW).missing, true);
  const s = series(dry);
  s.hours = s.hours.filter((h) => h.time < `${TODAY}T20:00`);
  const r = evaluate(s, defaultRules, NOW);
  assert.equal(r.missing, true);
  assert.deepEqual(r.active, []);
});

test('ngưỡng lấy từ dữ liệu quy tắc, không viết cứng', () => {
  const strict = { ...defaultRules, version: 2, thresholds: { ...defaultRules.thresholds, heavyRainMm: 100 } };
  const r = evaluate(series([0, 0, 0, 0, 0, 0, 0, 48, 48, 0, 0, 0, 0, 0]), strict, NOW);
  assert.ok(!r.active.some((a) => a.ruleId === 'heavy_rain'));
  assert.equal(r.ruleVersion, 2);
});
