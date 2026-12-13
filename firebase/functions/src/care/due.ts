// Bản TypeScript của DueCalculator + CareOverview.dueGroups (app/lib/domain/logic).
// Hai bản cùng chạy bộ dữ liệu mẫu shared/fixtures/care_cases.json để không lệch nhau.

import { addDays, dateOf, daysBetween } from './dates.js';
import { type Area, areaOf, LocationResolver } from './location.js';
import type { CareData, CareTaskType, Plant } from './model.js';

export const DEFAULT_FERTILIZE_DAYS = 14;

export interface DueTask {
  plantId: string;
  dueDate: string;
  daysOverdue: number;
  lastDoneDate: string | null;
}

export interface DueGroup {
  area: Area;
  tasks: DueTask[];
}

export function dueTasks(data: CareData, today: string, taskType: CareTaskType = 'fertilize'): DueTask[] {
  const resolver = new LocationResolver(data.spaces, data.shelves);
  const byPlant = new Map<string, number>();
  const byZone = new Map<string, number>();
  for (const s of data.schedules) {
    if (s.taskType !== taskType) continue;
    (s.target.kind === 'plant' ? byPlant : byZone).set(s.target.id, s.intervalDays);
  }
  const lastDone = new Map<string, string>();
  for (const e of data.events) {
    if (e.type !== taskType) continue;
    for (const id of e.plantIds) {
      const prev = lastDone.get(id);
      if (prev === undefined || e.occurredAt > prev) lastDone.set(id, e.occurredAt);
    }
  }
  const codes = new Map(data.plants.map((p) => [p.id, p.code]));
  const result: DueTask[] = [];
  for (const plant of data.plants) {
    if (plant.status !== 'alive') continue;
    const zoneId = resolver.resolve(plant)?.zone?.id;
    const interval =
      byPlant.get(plant.id) ??
      (zoneId ? byZone.get(zoneId) : undefined) ??
      (taskType === 'fertilize' ? (data.defaultFertilizeDays ?? DEFAULT_FERTILIZE_DAYS) : undefined);
    if (interval === undefined) continue;
    const last = lastDone.get(plant.id);
    const due = last === undefined ? today : addDays(dateOf(last), interval);
    const overdue = daysBetween(due, today);
    if (overdue < 0) continue;
    result.push({ plantId: plant.id, dueDate: due, daysOverdue: overdue, lastDoneDate: last ? dateOf(last) : null });
  }
  result.sort((a, b) =>
    b.daysOverdue - a.daysOverdue || compare(codes.get(a.plantId) ?? a.plantId, codes.get(b.plantId) ?? b.plantId));
  return result;
}

export function dueGroups(data: CareData, today: string): DueGroup[] {
  const resolver = new LocationResolver(data.spaces, data.shelves);
  const plants = new Map<string, Plant>(data.plants.map((p) => [p.id, p]));
  const groups = new Map<string, DueGroup>();
  for (const t of dueTasks(data, today)) {
    const area = areaOf(resolver.resolve(plants.get(t.plantId)!));
    const g = groups.get(area.key) ?? { area, tasks: [] };
    g.tasks.push(t);
    groups.set(area.key, g);
  }
  const maxOverdue = (g: DueGroup) => Math.max(0, ...g.tasks.map((t) => t.daysOverdue));
  return [...groups.values()].sort((a, b) => {
    if (a.area.key === 'none' || b.area.key === 'none') return a.area.key === 'none' ? 1 : -1;
    return maxOverdue(b) - maxOverdue(a) || compare(a.area.title, b.area.title);
  });
}

/** So sánh theo đơn vị UTF-16 như String.compareTo của Dart. */
function compare(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}
