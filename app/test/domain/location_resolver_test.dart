import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/location_resolver.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/space.dart';

void main() {
  // Ban công: nửa trên có mái che, phần còn lại hứng mưa (giống khung S6).
  const covered = Zone(
    id: 'z-covered',
    name: 'Mái che',
    condition: ZoneCondition.covered,
    rect: NormalizedRect(left: 0, top: 0, width: 1, height: 0.4),
  );
  const corner = Zone(
    id: 'z-corner',
    name: 'Góc trong nhà',
    condition: ZoneCondition.indoor,
    rect: NormalizedRect(left: 0, top: 0, width: 0.2, height: 0.2),
  );
  const balcony = Space(
    id: 's1',
    name: 'Ban công',
    defaultCondition: ZoneCondition.rainExposed,
    zones: [covered, corner],
  );
  const shelf = Shelf(
    id: 'k1',
    spaceId: 's1',
    name: 'Kệ 3 tầng',
    position: NormalizedPoint(0.5, 0.2),
    tierCount: 3,
  );

  Plant plant(String id, PlantPlacement placement,
          {PlantStatus status = PlantStatus.alive}) =>
      Plant(
        id: id,
        code: 'KL-0001',
        cultivarName: 'Anthurium',
        purchaseDate: DateTime(2026, 3, 12),
        placement: placement,
        status: status,
      );

  final resolver =
      LocationResolver(spaces: const [balcony], shelves: const [shelf]);

  group('zoneAt', () {
    test('điểm trong vùng mái che', () {
      expect(LocationResolver.zoneAt(balcony, const NormalizedPoint(0.6, 0.1)),
          covered);
    });

    test('vùng nhỏ nhất thắng khi chồng nhau', () {
      expect(LocationResolver.zoneAt(balcony, const NormalizedPoint(0.1, 0.1)),
          corner);
    });

    test('ngoài mọi vùng trả null', () {
      expect(LocationResolver.zoneAt(balcony, const NormalizedPoint(0.5, 0.9)),
          isNull);
    });

    test('điểm trên cạnh được tính là trong vùng', () {
      expect(LocationResolver.zoneAt(balcony, const NormalizedPoint(0.5, 0.4)),
          covered);
    });
  });

  group('resolve', () {
    test('cây chưa đặt không có vị trí', () {
      expect(resolver.resolve(plant('p', const Unplaced())), isNull);
    });

    test('cây trên sơ đồ ngoài vùng nhận điều kiện mặc định', () {
      final loc = resolver.resolve(plant(
          'p', const OnMap(spaceId: 's1', point: NormalizedPoint(0.5, 0.9))));
      expect(loc!.zone, isNull);
      expect(loc.condition, ZoneCondition.rainExposed);
    });

    test('cây trên kệ thừa kế vùng tại vị trí kệ, mọi tầng như nhau', () {
      for (var tier = 0; tier < 3; tier++) {
        final loc = resolver.resolve(
            plant('p', OnShelf(shelfId: 'k1', tier: tier, order: 0)));
        expect(loc!.zone, covered);
        expect(loc.condition, ZoneCondition.covered);
      }
    });

    test('kệ hoặc không gian không còn tồn tại trả null', () {
      expect(
          resolver.resolve(
              plant('p', const OnShelf(shelfId: 'gone', tier: 0, order: 0))),
          isNull);
      expect(
          resolver.resolve(plant('p',
              const OnMap(spaceId: 'gone', point: NormalizedPoint(0, 0)))),
          isNull);
    });
  });

  test('alivePlantIdsInZone gồm cây trên sơ đồ và trên kệ, bỏ cây đã chết', () {
    final plants = [
      plant('map', const OnMap(spaceId: 's1', point: NormalizedPoint(0.7, 0.3))),
      plant('shelf', const OnShelf(shelfId: 'k1', tier: 2, order: 1)),
      plant('rain', const OnMap(spaceId: 's1', point: NormalizedPoint(0.7, 0.8))),
      plant('dead', const OnMap(spaceId: 's1', point: NormalizedPoint(0.7, 0.3)),
          status: PlantStatus.dead),
    ];
    expect(resolver.alivePlantIdsInZone(plants, 'z-covered'), ['map', 'shelf']);
  });
}
