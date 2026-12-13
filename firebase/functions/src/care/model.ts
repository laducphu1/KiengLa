// Kiểu dữ liệu chăm sóc, cùng hình dạng với bản ghi Firestore mà ứng dụng Flutter ghi
// (xem app/lib/data/mappers/mappers.dart). Thời điểm đã đổi sang giờ Việt Nam.

export type Condition = 'covered' | 'rainExposed' | 'indoor';

export const conditionLabel: Record<Condition, string> = {
  covered: 'Mái che',
  rainExposed: 'Hứng mưa',
  indoor: 'Trong nhà',
};

export interface Point { x: number; y: number }
export interface Rect { left: number; top: number; width: number; height: number }
export interface Zone { id: string; name: string; condition: Condition; rect: Rect }
export interface Space { id: string; name: string; defaultCondition: Condition; zones: Zone[] }
export interface Shelf { id: string; spaceId: string; name: string; position: Point; tierCount: number }

export type Placement =
  | { kind: 'unplaced' }
  | { kind: 'map'; spaceId: string; x: number; y: number }
  | { kind: 'shelf'; shelfId: string; tier: number; order: number };

export type PlantStatus = 'alive' | 'dead' | 'givenAway';

export interface Plant {
  id: string;
  code: string;
  cultivarName: string;
  status: PlantStatus;
  placement: Placement;
}

export type CareTaskType = 'water' | 'fertilize' | 'spray' | 'repot' | 'check' | 'note';

export interface CareEvent {
  id: string;
  type: CareTaskType;
  /** Giờ địa phương (Việt Nam), dạng "YYYY-MM-DDTHH:mm". */
  occurredAt: string;
  plantIds: string[];
  ruleId?: string;
}

export interface CareSchedule {
  id: string;
  taskType: CareTaskType;
  intervalDays: number;
  target: { kind: 'plant' | 'zone'; id: string };
}

export interface CareData {
  plants: Plant[];
  spaces: Space[];
  shelves: Shelf[];
  events: CareEvent[];
  schedules: CareSchedule[];
  /** Chu kỳ bón mặc định của người dùng (users/{uid}.defaultFertilizeDays); thiếu thì 14. */
  defaultFertilizeDays?: number;
}
