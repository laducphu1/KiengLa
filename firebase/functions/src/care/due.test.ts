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
