import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/placement.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';

void main() {
  Plant p(String id, [PlantPlacement placement = const Unplaced()]) => Plant(
        id: id,
        code: id,
        cultivarName: id,
        purchaseDate: DateTime(2026, 1, 1),
        placement: placement,
      );

  OnShelf at(int tier, int order) => OnShelf(shelfId: 'k', tier: tier, order: order);

  /// Áp các cập nhật lên danh sách, như khi lưu vào kho.
  List<Plant> apply(List<Plant> all, List<Plant> updates) {
    final byId = {for (final x in all) x.id: x};
    for (final u in updates) {
      byId[u.id] = u;
    }
    return byId.values.toList();
  }

  List<String> tier(List<Plant> all, int t) =>
      [for (final x in plantsOnTier(all, 'k', t)) x.id];

  group('rectFromDrag', () {
    test('kéo theo hướng bất kỳ ra cùng một hình', () {
      const a = NormalizedPoint(0.6, 0.1);
      const b = NormalizedPoint(0.1, 0.5);
      final r = rectFromDrag(a, b)!;
      expect(r, rectFromDrag(b, a));
      expect((r.left, r.top), (0.1, 0.1));
      expect(r.width, closeTo(0.5, 1e-9));
      expect(r.height, closeTo(0.4, 1e-9));
    });

    test('quá nhỏ (chạm nhầm) thì không tạo vùng', () {
      expect(rectFromDrag(const NormalizedPoint(0.5, 0.5), const NormalizedPoint(0.52, 0.9)),
          isNull);
    });

    test('vừa chạm chưa kéo (kích thước 0) thì null, kể cả khi minSide = 0', () {
      const a = NormalizedPoint(0.3, 0.3);
      expect(rectFromDrag(a, a, minSide: 0), isNull);
      expect(rectFromDrag(a, const NormalizedPoint(0.3, 0.8), minSide: 0), isNull);
    });

    test('clampedPoint kẹp vào khung', () {
      expect(clampedPoint(-0.2, 1.4), const NormalizedPoint(0, 1));
    });
  });

  group('kệ', () {
    test('đặt vào cuối tầng, rồi chèn vào giữa', () {
      var all = [p('a', at(0, 0)), p('b', at(0, 1)), p('x')];
      all = apply(all, placeOnShelf(all, 'x', 'k', 0));
      expect(tier(all, 0), ['a', 'b', 'x']);

      all = [...all, p('y')];
      all = apply(all, placeOnShelf(all, 'y', 'k', 0, index: 1));
      expect(tier(all, 0), ['a', 'y', 'b', 'x']);
    });

    test('chuyển sang tầng khác thì tầng cũ dồn lại, thứ tự liền mạch', () {
      var all = [p('a', at(0, 0)), p('b', at(0, 1)), p('c', at(0, 2))];
      all = apply(all, placeOnShelf(all, 'a', 'k', 2));
      expect(tier(all, 0), ['b', 'c']);
      expect(tier(all, 2), ['a']);
      expect([for (final x in plantsOnTier(all, 'k', 0)) (x.placement as OnShelf).order],
          [0, 1]);
    });

    test('đổi chỗ trong cùng tầng', () {
      var all = [p('a', at(1, 0)), p('b', at(1, 1)), p('c', at(1, 2))];
      all = apply(all, placeOnShelf(all, 'c', 'k', 1, index: 0));
      expect(tier(all, 1), ['c', 'a', 'b']);
    });

    test('chỉ trả về cây thật sự thay đổi', () {
      final all = [p('a', at(0, 0)), p('b', at(0, 1)), p('x')];
      final updates = placeOnShelf(all, 'x', 'k', 0);
      expect(updates.map((u) => u.id), ['x']);
    });
  });

  group('sơ đồ và khay', () {
    test('rời kệ lên sơ đồ: tầng cũ dồn lại', () {
      var all = [p('a', at(0, 0)), p('b', at(0, 1))];
      all = apply(all, placeOnMap(all, 'a', 's', const NormalizedPoint(0.3, 0.3)));
      expect(all.firstWhere((x) => x.id == 'a').placement,
          const OnMap(spaceId: 's', point: NormalizedPoint(0.3, 0.3)));
      expect((all.firstWhere((x) => x.id == 'b').placement as OnShelf).order, 0);
    });

    test('về khay Chưa đặt; cây đã ở khay thì không đổi gì', () {
      final all = [p('a', at(0, 0)), p('z')];
      expect(unplace(all, 'a').single.placement, const Unplaced());
      expect(unplace(all, 'z'), isEmpty);
    });
  });

  group('xoá kệ, giảm tầng, xoá không gian', () {
    final all = [
      p('t0', at(0, 0)),
      p('t2', at(2, 0)),
      p('map', const OnMap(spaceId: 's', point: NormalizedPoint(0.1, 0.1))),
      p('other', const OnMap(spaceId: 's2', point: NormalizedPoint(0.1, 0.1))),
    ];

    test('giảm từ 3 xuống 2 tầng: cây tầng 3 về khay', () {
      expect(displacedByShelf(all, 'k', newTierCount: 2).map((x) => x.id), ['t2']);
    });

    test('xoá kệ: mọi cây trên kệ về khay', () {
      expect(displacedByShelf(all, 'k').map((x) => x.id), ['t0', 't2']);
    });

    test('xoá không gian: cây trên sơ đồ và trên kệ của nó về khay', () {
      expect(displacedBySpace(all, 's', {'k'}).map((x) => x.id), ['t0', 't2', 'map']);
    });
  });
}
