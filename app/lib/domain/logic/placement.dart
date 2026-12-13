import '../models/geometry.dart';
import '../models/plant.dart';

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// Điểm chuẩn hoá từ toạ độ bất kỳ, kẹp vào khung sơ đồ.
NormalizedPoint clampedPoint(double x, double y) =>
    NormalizedPoint(_clamp01(x), _clamp01(y));

/// Vùng hình chữ nhật từ hai góc người dùng kéo (theo hướng bất kỳ).
/// Null nếu cạnh ngắn hơn [minSide], để chạm nhầm không tạo vùng tí hon.
NormalizedRect? rectFromDrag(
  NormalizedPoint a,
  NormalizedPoint b, {
  double minSide = 0.05,
}) {
  final left = a.x < b.x ? a.x : b.x;
  final top = a.y < b.y ? a.y : b.y;
  final width = (a.x - b.x).abs();
  final height = (a.y - b.y).abs();
  // Kích thước 0 (vừa chạm, chưa kéo) luôn bị loại, kể cả khi minSide = 0.
  if (width <= 0 || height <= 0 || width < minSide || height < minSide) return null;
  return NormalizedRect(left: left, top: top, width: width, height: height);
}

/// Cây trên một tầng của kệ, theo thứ tự trái sang phải.
List<Plant> plantsOnTier(Iterable<Plant> plants, String shelfId, int tier) {
  final list = [
    for (final p in plants)
      if (p.placement case OnShelf(shelfId: final s, tier: final t)
          when s == shelfId && t == tier)
        p,
  ];
  list.sort((a, b) =>
      (a.placement as OnShelf).order.compareTo((b.placement as OnShelf).order));
  return list;
}

/// Đánh lại thứ tự 0..n-1 cho [ordered]; chỉ trả về cây có thay đổi.
List<Plant> _reindex(List<Plant> ordered, String shelfId, int tier) => [
      for (var i = 0; i < ordered.length; i++)
        if (ordered[i].placement != OnShelf(shelfId: shelfId, tier: tier, order: i))
          ordered[i].copyWith(
              placement: OnShelf(shelfId: shelfId, tier: tier, order: i)),
    ];

/// Cây còn lại trên tầng cũ được dồn lại khi một cây rời đi.
List<Plant> _closeGap(Iterable<Plant> all, Plant moving) {
  if (moving.placement case OnShelf(:final shelfId, :final tier)) {
    final rest =
        plantsOnTier(all, shelfId, tier).where((p) => p.id != moving.id).toList();
    return _reindex(rest, shelfId, tier);
  }
  return const [];
}

/// Gộp các bản cập nhật theo ID; bản sau thắng.
List<Plant> _merge(Iterable<Plant> updates) =>
    {for (final p in updates) p.id: p}.values.toList();

/// Đặt cây vào [tier] của kệ, trước vị trí [index] (null hoặc quá cuối = cuối
/// hàng). Trả về mọi cây cần lưu, gồm các cây bị dồn thứ tự.
List<Plant> placeOnShelf(
  Iterable<Plant> all,
  String plantId,
  String shelfId,
  int tier, {
  int? index,
}) {
  final moving = all.firstWhere((p) => p.id == plantId);
  final target =
      plantsOnTier(all, shelfId, tier).where((p) => p.id != plantId).toList();
  final at = (index == null || index > target.length) ? target.length : index;
  target.insert(at < 0 ? 0 : at, moving);
  return _merge([..._closeGap(all, moving), ..._reindex(target, shelfId, tier)]);
}

/// Đặt cây lên sơ đồ của không gian tại [point].
List<Plant> placeOnMap(
  Iterable<Plant> all,
  String plantId,
  String spaceId,
  NormalizedPoint point,
) {
  final moving = all.firstWhere((p) => p.id == plantId);
  return _merge([
    ..._closeGap(all, moving),
    moving.copyWith(placement: OnMap(spaceId: spaceId, point: point)),
  ]);
}

/// Đưa cây về khay "Chưa đặt".
List<Plant> unplace(Iterable<Plant> all, String plantId) {
  final moving = all.firstWhere((p) => p.id == plantId);
  if (moving.placement is Unplaced) return const [];
  return _merge([
    ..._closeGap(all, moving),
    moving.copyWith(placement: const Unplaced()),
  ]);
}

/// Cây bị đưa về "Chưa đặt" khi xoá kệ ([newTierCount] null) hoặc khi giảm số
/// tầng (cây trên các tầng không còn).
List<Plant> displacedByShelf(
  Iterable<Plant> all,
  String shelfId, {
  int? newTierCount,
}) =>
    [
      for (final p in all)
        if (p.placement case OnShelf(shelfId: final s, :final tier)
            when s == shelfId && (newTierCount == null || tier >= newTierCount))
          p.copyWith(placement: const Unplaced()),
    ];

/// Cây bị đưa về "Chưa đặt" khi xoá không gian: cây trên sơ đồ của nó và cây
/// trên các kệ của nó.
List<Plant> displacedBySpace(
  Iterable<Plant> all,
  String spaceId,
  Set<String> shelfIdsInSpace,
) =>
    [
      for (final p in all)
        if (switch (p.placement) {
          OnMap(spaceId: final s) => s == spaceId,
          OnShelf(:final shelfId) => shelfIdsInSpace.contains(shelfId),
          Unplaced() => false,
        })
          p.copyWith(placement: const Unplaced()),
    ];
