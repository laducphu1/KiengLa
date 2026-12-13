import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/location_resolver.dart';
import 'package:kieng_la/domain/logic/quick_place.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/space.dart';

void main() {
  const covered = Zone(
    id: 'z-covered',
    name: 'Mái che',
    condition: ZoneCondition.covered,
    rect: NormalizedRect(left: 0, top: 0, width: 1, height: 0.4),
  );
  // Vùng nhỏ nằm trong vùng lớn: vùng nhỏ thắng (LocationResolver).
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

  test('liệt kê từng vùng rồi phần còn lại, nhãn có tên không gian', () {
    final o = placeOptions([balcony]);
    expect([for (final x in o) x.label],
        ['Ban công · Mái che', 'Ban công · Góc trong nhà', 'Ban công · Hứng mưa']);
    expect(o.last.zoneId, isNull);
    expect(o.last.condition, ZoneCondition.rainExposed);
  });

  test('không gian bị vùng phủ kín thì không có "phần còn lại"', () {
    const full = Space(id: 's2', name: 'Phòng khách', defaultCondition: ZoneCondition.indoor, zones: [
      Zone(id: 'z', name: 'Trong nhà', condition: ZoneCondition.indoor, rect: NormalizedRect.full),
    ]);
    expect([for (final x in placeOptions([full])) x.zoneId], ['z']);
  });

  test('điểm chọn luôn thuộc đúng vùng, kể cả vùng lớn có vùng nhỏ bên trong', () {
    for (final zoneId in ['z-covered', 'z-corner', null]) {
      final p = pointForNewPlant(balcony, zoneId, const [])!;
      expect(LocationResolver.zoneAt(balcony, p)?.id, zoneId, reason: '$zoneId');
    }
  });

  test('cây sau tránh chỗ cây trước, không đè lên nhau', () {
    final taken = <NormalizedPoint>[];
    for (var i = 0; i < 4; i++) {
      final p = pointForNewPlant(balcony, 'z-covered', taken)!;
      expect(taken, isNot(contains(p)));
      expect(LocationResolver.zoneAt(balcony, p)?.id, 'z-covered');
      taken.add(p);
    }
  });
}
