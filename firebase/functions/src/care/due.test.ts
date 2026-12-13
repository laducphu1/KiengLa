import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { dueGroups, dueTasks } from './due.js';
import type { CareData } from './model.js';

const fixturePath = fileURLToPath(new URL('../../../../shared/fixtures/care_cases.json', import.meta.url));
const fixtures = JSON.parse(readFileSync(fixturePath, 'utf8'));

for (const c of fixtures.cases) {
  test(`dữ liệu mẫu dùng chung: ${c.name}`, () => {
    const data: CareData = { ...fixtures.base, events: c.events, schedules: c.schedules };
    assert.deepEqual(
      dueTasks(data, c.today).map((t) => [t.plantId, t.daysOverdue]),
      c.expected.due,
    );
    assert.deepEqual(
      dueGroups(data, c.today).map((g) => [g.area.key, g.area.title, g.tasks.map((t) => t.plantId)]),
      c.expected.groups,
    );
  });
}

test('chu kỳ mặc định của người dùng thay cho 14 ngày; lịch riêng vẫn thắng', () => {
  const data: CareData = {
    plants: [
      { id: 'a', code: 'KL-0001', cultivarName: 'A', status: 'alive', placement: { kind: 'unplaced' } },
      { id: 'b', code: 'KL-0002', cultivarName: 'B', status: 'alive', placement: { kind: 'unplaced' } },
    ],
    spaces: [],
    shelves: [],
    events: [{ id: 'e', type: 'fertilize', occurredAt: '2026-12-01T17:00', plantIds: ['a', 'b'] }],
    schedules: [{ id: 's', taskType: 'fertilize', intervalDays: 30, target: { kind: 'plant', id: 'b' } }],
  };
  assert.deepEqual(dueTasks(data, '2026-12-11'), [], 'mặc định 14 ngày: chưa đến hạn');
  data.defaultFertilizeDays = 7;
  assert.deepEqual(dueTasks(data, '2026-12-11').map((t) => [t.plantId, t.daysOverdue]), [['a', 3]]);
});
