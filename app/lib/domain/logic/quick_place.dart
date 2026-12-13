import 'package:equatable/equatable.dart';

import '../models/geometry.dart';
import '../models/space.dart';
import 'location_resolver.dart';

/// Một chỗ chọn nhanh khi thêm cây: một vùng đã vẽ, hoặc phần còn lại của
/// không gian (ngoài mọi vùng).
class PlaceOption extends Equatable {
  const PlaceOption({
    required this.spaceId,
    required this.zoneId,
    required this.label,
    required this.condition,
  });

  final String spaceId;

  /// Null là phần còn lại của không gian.
  final String? zoneId;

  /// Ví dụ "Ban công · Mái che".
  final String label;

  final ZoneCondition condition;

  @override
  List<Object?> get props => [spaceId, zoneId, label, condition];
}

/// Các chỗ chọn được, theo thứ tự không gian rồi vùng; phần còn lại đứng sau
/// các vùng của cùng không gian, chỉ khi còn chỗ ngoài mọi vùng.
List<PlaceOption> placeOptions(Iterable<Space> spaces) => [
      for (final s in spaces) ...[
        for (final z in s.zones)
          if (_candidates(s, z.id).isNotEmpty)
            PlaceOption(spaceId: s.id, zoneId: z.id, label: '${s.name} · ${z.name}', condition: z.condition),
        if (_candidates(s, null).isNotEmpty)
          PlaceOption(
            spaceId: s.id,
            zoneId: null,
            label: '${s.name} · ${conditionLabel(s.defaultCondition)}',
            condition: s.defaultCondition,
          ),
      ],
    ];

/// Điểm đặt cây mới trong [zoneId] (null: phần còn lại) của [space], xa nhất
/// các chậu và kệ đã có ([taken]) để không đè lên nhau. Null khi không còn
/// điểm nào thuộc đúng vùng đó (ví dụ vùng bị vùng nhỏ hơn che kín).
NormalizedPoint? pointForNewPlant(Space space, String? zoneId, Iterable<NormalizedPoint> taken) {
  final points = _candidates(space, zoneId);
  if (points.isEmpty) return null;
  final others = taken.toList();
  final center = _centerOf(space, zoneId);
  NormalizedPoint? best;
  var bestScore = double.negativeInfinity;
  for (final p in points) {
    var nearest = double.infinity;
    for (final o in others) {
      final d = _dist2(p, o);
      if (d < nearest) nearest = d;
    }
    // Xa chậu khác là chính; khi ngang nhau thì gần giữa vùng hơn.
    final score = (others.isEmpty ? 0 : nearest) - _dist2(p, center) * 1e-3;
    if (score > bestScore) {
      bestScore = score;
      best = p;
    }
  }
  return best;
}

const _steps = 7;

List<NormalizedPoint> _candidates(Space space, String? zoneId) {
  final rect = zoneId == null
      ? NormalizedRect.full
      : space.zones.firstWhere((z) => z.id == zoneId).rect;
  // Chừa mép để chậu không nằm sát cạnh vùng.
  final insetX = rect.width * 0.12, insetY = rect.height * 0.12;
  final out = <NormalizedPoint>[];
  for (var i = 0; i < _steps; i++) {
    for (var j = 0; j < _steps; j++) {
      final x = rect.left + insetX + (rect.width - 2 * insetX) * i / (_steps - 1);
      final y = rect.top + insetY + (rect.height - 2 * insetY) * j / (_steps - 1);
      final p = NormalizedPoint(x.clamp(0, 1), y.clamp(0, 1));
      if (LocationResolver.zoneAt(space, p)?.id == zoneId) out.add(p);
    }
  }
  return out;
}

NormalizedPoint _centerOf(Space space, String? zoneId) {
  if (zoneId == null) return const NormalizedPoint(0.5, 0.5);
  final r = space.zones.firstWhere((z) => z.id == zoneId).rect;
  return NormalizedPoint(r.left + r.width / 2, r.top + r.height / 2);
}

double _dist2(NormalizedPoint a, NormalizedPoint b) {
  final dx = a.x - b.x, dy = a.y - b.y;
  return dx * dx + dy * dy;
}
