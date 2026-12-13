// Đọc dữ liệu một người dùng từ Firestore về kiểu của src/care/model.ts.

import type { DocumentData, Firestore } from 'firebase-admin/firestore';
import { Timestamp } from 'firebase-admin/firestore';
import { vnLocal } from './care/dates.js';
import type { CareData, CareEvent, CareSchedule, Condition, Placement, Plant, Shelf, Space } from './care/model.js';

const conditions: Condition[] = ['covered', 'rainExposed', 'indoor'];
const cond = (v: unknown): Condition => (conditions.includes(v as Condition) ? (v as Condition) : 'rainExposed');

function placement(p: DocumentData | undefined): Placement {
  if (p?.kind === 'map') return { kind: 'map', spaceId: p.spaceId, x: p.x, y: p.y };
  if (p?.kind === 'shelf') return { kind: 'shelf', shelfId: p.shelfId, tier: p.tier, order: p.order };
  return { kind: 'unplaced' };
}

export function plantFrom(id: string, d: DocumentData): Plant {
  return {
    id,
    code: d.code,
    cultivarName: d.cultivarName,
    status: d.status === 'dead' || d.status === 'givenAway' ? d.status : 'alive',
    placement: placement(d.placement),
  };
}

export function spaceFrom(id: string, d: DocumentData): Space {
  return {
    id,
    name: d.name,
    defaultCondition: cond(d.defaultCondition),
    zones: (d.zones ?? []).map((z: DocumentData) => ({ id: z.id, name: z.name, condition: cond(z.condition), rect: z.rect })),
  };
}

export function shelfFrom(id: string, d: DocumentData): Shelf {
  return { id, spaceId: d.spaceId, name: d.name, position: d.position, tierCount: d.tierCount };
}

export function eventFrom(id: string, d: DocumentData): CareEvent {
  const at = d.occurredAt instanceof Timestamp ? d.occurredAt.toDate() : new Date(d.occurredAt);
  return { id, type: d.type, occurredAt: vnLocal(at), plantIds: d.plantIds ?? [], ruleId: d.ruleId ?? undefined };
}

export function scheduleFrom(id: string, d: DocumentData): CareSchedule {
  return { id, taskType: d.taskType, intervalDays: d.intervalDays, target: d.target };
}

/** Bản ghi bón phân cũ hơn chừng này không ảnh hưởng tới hạn (chu kỳ tối đa 365 ngày). */
const EVENT_LOOKBACK_DAYS = 400;

export async function loadCareData(db: Firestore, uid: string, now: Date): Promise<CareData> {
  const user = db.collection('users').doc(uid);
  const since = Timestamp.fromMillis(now.getTime() - EVENT_LOOKBACK_DAYS * 86_400_000);
  const [plants, spaces, shelves, events, schedules] = await Promise.all([
    user.collection('plants').get(),
    user.collection('spaces').get(),
    user.collection('shelves').get(),
    user.collection('careEvents').where('type', '==', 'fertilize').where('occurredAt', '>=', since).get(),
    user.collection('schedules').get(),
  ]);
  return {
    plants: plants.docs.map((d) => plantFrom(d.id, d.data())),
    spaces: spaces.docs.map((d) => spaceFrom(d.id, d.data())),
    shelves: shelves.docs.map((d) => shelfFrom(d.id, d.data())),
    events: events.docs.map((d) => eventFrom(d.id, d.data())),
    schedules: schedules.docs.map((d) => scheduleFrom(d.id, d.data())),
  };
}
