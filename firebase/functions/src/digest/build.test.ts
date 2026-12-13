import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import type { CareData } from '../care/model.js';
import { defaultRules } from '../rules/default_rules.js';
import type { WeatherAdvice } from '../rules/types.js';
import { buildDigest, notificationText, shouldSend } from './build.js';

const fixtures = JSON.parse(readFileSync(
  fileURLToPath(new URL('../../../../shared/fixtures/care_cases.json', import.meta.url)), 'utf8'));
const TODAY = '2026-12-12';

function data(events: CareData['events'] = []): CareData {
  return { ...fixtures.base, events, schedules: [] };
}

/** Mọi cây đã bón hôm qua: không còn việc theo lịch. */
const allFed = [{ id: 'x', type: 'fertilize' as const, occurredAt: '2026-12-11T17:00', plantIds: ['a', 'b', 'c', 'd', 'f'] }];

const noWeather: WeatherAdvice = { evaluatedAt: `${TODAY}T17:00`, ruleVersion: 1, missing: false, summary: null, active: [] };
const rule = (id: string) => defaultRules.rules.find((r) => r.id === id)!;
const withRule = (id: string, reason: string, remind = true): WeatherAdvice => ({
  ...noWeather,
  active: [{ ruleId: id, ruleVersion: 1, situation: rule(id).situation, title: rule(id).title, reason, remind, advice: rule(id).advice, fertilize: rule(id).fertilize }],
});

test('không có việc và không có rủi ro thời tiết: không gửi (FR4.4)', () => {
  const d = buildDigest(data(allFed), noWeather, TODAY);
  assert.equal(shouldSend(d), false);
});

test('mưa lớn: việc chia theo vùng điều kiện, mỗi việc kèm lý do và quy tắc nguồn', () => {
  const d = buildDigest(data(allFed), withRule('heavy_rain', 'Dự báo mưa 48 mm trong 24 giờ tới'), TODAY);
  assert.deepEqual(d.items.map((i) => [i.areaKey, i.plantIds]), [['space:s1', ['c']], ['zone:z1', ['a', 'b', 'f']]]);
  assert.match(d.items[0].text, /^Kiểm tra lỗ thoát/);
  assert.equal(d.items[0].reason, 'Dự báo mưa 48 mm trong 24 giờ tới');
  assert.equal(d.items[0].ruleId, 'heavy_rain');
  assert.equal(d.fertilizeNote, null, 'không có việc bón thì không cần ghi chú hoãn');
  assert.equal(shouldSend(d), true);
});

test('ngày không nhắc trong đợt mưa: không có việc thời tiết, không gửi, nhưng vẫn hoãn bón', () => {
  const quiet = withRule('long_rain', 'Mưa 6 ngày liên tiếp, 10/12 đến 15/12', false);
  assert.equal(shouldSend(buildDigest(data(allFed), quiet, TODAY)), false);
  const d = buildDigest(data([]), quiet, TODAY);
  assert.ok(d.items.every((i) => i.kind === 'fertilize'));
  assert.match(d.fertilizeNote ?? '', /^Hoãn bón phân: mưa 6 ngày/);
});

test('việc bón đến hạn gom theo chỗ đặt; mưa thì kèm ghi chú hoãn', () => {
  const d = buildDigest(data(), withRule('long_rain', 'Mưa 4 ngày liên tiếp, 10/12 đến 13/12'), TODAY);
  const fert = d.items.filter((i) => i.kind === 'fertilize');
  assert.deepEqual(fert.map((i) => [i.areaTitle, i.text]), [
    ['Ban công · Hứng mưa', 'Bón phân 1 cây'],
    ['Ban công · Mái che', 'Bón phân 3 cây'],
    ['Chưa đặt chỗ', 'Bón phân 1 cây'],
  ]);
  assert.equal(d.fertilizeNote, 'Hoãn bón phân: mưa 4 ngày liên tiếp, 10/12 đến 13/12');
});

test('thiếu thời tiết vẫn gửi việc theo lịch và ghi rõ (FR4.6)', () => {
  const d = buildDigest(data(), { ...noWeather, missing: true }, TODAY);
  assert.equal(d.weatherMissing, true);
  assert.equal(shouldSend(d), true);
  assert.match(notificationText(d).body, /Chưa có dữ liệu thời tiết hôm nay$/);
});

test('nội dung thông báo: tiêu đề đếm việc, tối đa 3 dòng', () => {
  const d = buildDigest(data(), withRule('heat_dry', 'Dự báo 37°C, độ ẩm thấp nhất 45%'), TODAY);
  const n = notificationText(d);
  assert.equal(n.title, `Hôm nay có ${d.items.length} việc`);
  const lines = n.body.split('\n');
  assert.equal(lines.length, 4);
  assert.equal(lines[0], 'Ban công · Hứng mưa: tưới sáng sớm hoặc chiều mát, có thể 2 lần/ngày');
  assert.equal(lines[3], `và ${d.items.length - 3} việc khác`);
});
