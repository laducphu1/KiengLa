import 'package:equatable/equatable.dart';

import '../models/geometry.dart';
import '../models/plant.dart';
import '../models/space.dart';

/// Nơi một cây đang ở và điều kiện áp dụng cho nó.
class ResolvedLocation extends Equatable {
  const ResolvedLocation({
    required this.space,
    required this.zone,
    required this.condition,
  });

  final Space space;

  /// Null khi cây nằm ngoài mọi vùng đã vẽ (dùng điều kiện mặc định).
  final Zone? zone;

  final ZoneCondition condition;

  @override
  List<Object?> get props => [space, zone, condition];
}

/// Suy ra vùng và điều kiện của cây từ vị trí (PRD FR2.3).
class LocationResolver {
  LocationResolver({
    required Iterable<Space> spaces,
    required Iterable<Shelf> shelves,
  })  : _spaces = {for (final s in spaces) s.id: s},
        _shelves = {for (final s in shelves) s.id: s};

  final Map<String, Space> _spaces;
  final Map<String, Shelf> _shelves;

  /// Vùng chứa [point]. Khi các vùng chồng nhau, vùng nhỏ nhất thắng, vì
  /// người dùng thường vẽ vùng nhỏ bên trong vùng lớn để chỉ một chỗ cụ thể.
  static Zone? zoneAt(Space space, NormalizedPoint point) {
    Zone? best;
    for (final zone in space.zones) {
      if (!zone.rect.contains(point)) continue;
      if (best == null || zone.rect.area < best.rect.area) best = zone;
    }
    return best;
  }

  /// Null khi cây chưa được đặt, hoặc trỏ tới không gian/kệ không còn tồn tại.
  ResolvedLocation? resolve(Plant plant) {
    switch (plant.placement) {
      case Unplaced():
        return null;
      case OnMap(:final spaceId, :final point):
        return _at(spaceId, point);
      case OnShelf(:final shelfId):
        final shelf = _shelves[shelfId];
        if (shelf == null) return null;
        return _at(shelf.spaceId, shelf.position);
    }
  }

  ResolvedLocation? _at(String spaceId, NormalizedPoint point) {
    final space = _spaces[spaceId];
    if (space == null) return null;
    final zone = zoneAt(space, point);
    return ResolvedLocation(
      space: space,
      zone: zone,
      condition: zone?.condition ?? space.defaultCondition,
    );
  }

  /// ID các cây còn sống đang nằm trong [zoneId]; dùng khi xác nhận theo vùng.
  List<String> alivePlantIdsInZone(Iterable<Plant> plants, String zoneId) => [
        for (final p in plants)
          if (p.isAlive && resolve(p)?.zone?.id == zoneId) p.id,
      ];
}

/// Vị trí đọc được cho người dùng, ví dụ "Kệ sắt, tầng 2 · Ban công · Mái che".
String describePlacement(Plant plant, Iterable<Space> spaces, Iterable<Shelf> shelves) {
  final resolver = LocationResolver(spaces: spaces, shelves: shelves);
  final loc = resolver.resolve(plant);
  final where = loc == null ? null : '${loc.space.name} · ${loc.zone?.name ?? conditionLabel(loc.condition)}';
  return switch (plant.placement) {
    Unplaced() => 'Chưa đặt',
    OnMap() => where ?? 'Không gian đã bị xoá',
    OnShelf(:final shelfId, :final tier) => () {
        final shelf = shelves.where((k) => k.id == shelfId).firstOrNull;
        if (shelf == null || where == null) return 'Kệ đã bị xoá';
        return '${shelf.name}, tầng ${tier + 1} · $where';
      }(),
  };
}
