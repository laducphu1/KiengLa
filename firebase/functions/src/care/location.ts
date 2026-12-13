import { type Condition, conditionLabel, type Plant, type Point, type Shelf, type Space, type Zone } from './model.js';

export interface ResolvedLocation {
  space: Space;
  zone: Zone | null;
  condition: Condition;
}

/** Vùng chứa điểm; vùng nhỏ nhất thắng khi chồng nhau (giống LocationResolver bên Dart). */
export function zoneAt(space: Space, p: Point): Zone | null {
  let best: Zone | null = null;
  for (const z of space.zones) {
    const r = z.rect;
    const inside = p.x >= r.left && p.x <= r.left + r.width && p.y >= r.top && p.y <= r.top + r.height;
    if (!inside) continue;
    if (best === null || r.width * r.height < best.rect.width * best.rect.height) best = z;
  }
  return best;
}

export class LocationResolver {
  private readonly spaces: Map<string, Space>;
  private readonly shelves: Map<string, Shelf>;

  constructor(spaces: Space[], shelves: Shelf[]) {
    this.spaces = new Map(spaces.map((s) => [s.id, s]));
    this.shelves = new Map(shelves.map((s) => [s.id, s]));
  }

  resolve(plant: Plant): ResolvedLocation | null {
    const p = plant.placement;
    switch (p.kind) {
      case 'unplaced':
        return null;
      case 'map':
        return this.at(p.spaceId, { x: p.x, y: p.y });
      case 'shelf': {
        const shelf = this.shelves.get(p.shelfId);
        return shelf ? this.at(shelf.spaceId, shelf.position) : null;
      }
    }
  }

  private at(spaceId: string, point: Point): ResolvedLocation | null {
    const space = this.spaces.get(spaceId);
    if (!space) return null;
    const zone = zoneAt(space, point);
    return { space, zone, condition: zone?.condition ?? space.defaultCondition };
  }
}

/** Chỗ đặt dùng để gom việc: một vùng, phần chưa vẽ vùng của không gian, hoặc chưa đặt. */
export interface Area {
  key: string;
  title: string;
  condition: Condition | null;
  zoneId: string | null;
}

export function areaOf(loc: ResolvedLocation | null): Area {
  if (loc === null) return { key: 'none', title: 'Chưa đặt chỗ', condition: null, zoneId: null };
  if (loc.zone) {
    return {
      key: `zone:${loc.zone.id}`,
      title: `${loc.space.name} · ${loc.zone.name}`,
      condition: loc.condition,
      zoneId: loc.zone.id,
    };
  }
  return {
    key: `space:${loc.space.id}`,
    title: `${loc.space.name} · ${conditionLabel[loc.condition]}`,
    condition: loc.condition,
    zoneId: null,
  };
}
