import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/care_overview.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/domain/models/weather.dart';

void main() {
  final now = DateTime(2026, 12, 12, 17, 30);
  const balcony = Space(
    id: 's1',
    name: 'Ban công',
    defaultCondition: ZoneCondition.rainExposed,
    zones: [
      Zone(
          id: 'z1',
          name: 'Mái che',
          condition: ZoneCondition.covered,
          rect: NormalizedRect(left: 0, top: 0, width: 0.5, height: 1)),
    ],
  );
  Plant plant(String id, PlantPlacement p, {PlantStatus status = PlantStatus.alive}) => Plant(
      id: id, code: 'KL-$id', cultivarName: id, purchaseDate: DateTime(2026, 1, 1), placement: p, status: status);
  final plants = [
    plant('a', const OnMap(spaceId: 's1', point: NormalizedPoint(0.1, 0.1))),
    plant('b', const OnMap(spaceId: 's1', point: NormalizedPoint(0.2, 0.2))),
    plant('c', const OnMap(spaceId: 's1', point: NormalizedPoint(0.8, 0.5))),
    plant('d', const Unplaced()),
    plant('e', const OnMap(spaceId: 's1', point: NormalizedPoint(0.9, 0.9)), status: PlantStatus.dead),
  ];
  const rain = ActiveAdvice(
    ruleId: 'heavy_rain',
    ruleVersion: 1,
    title: 'Mưa lớn',
    reason: 'Dự báo mưa 48 mm trong 24 giờ tới',
    advice: {ZoneCondition.rainExposed: 'Kiểm tra lỗ thoát', ZoneCondition.covered: 'Tưới ít hơn'},
    fertilizeAction: FertilizeAction.postpone,
    fertilizeText: 'Hoãn bón phân',
  );
  WeatherSnapshot weather({DateTime? fetchedAt, List<ActiveAdvice> active = const [rain]}) => WeatherSnapshot(
        fetchedAt: fetchedAt ?? now.subtract(const Duration(hours: 2)),
        missing: false,
        summary: const WeatherSummary(
            next24hRainMm: 48, next24hTempMaxC: 24, next24hHumidityMinPct: 90, rainDaysAhead: 2),
        active: active,
      );
  CareOverview build({WeatherSnapshot? w, List<CareEvent> events = const []}) => CareOverview(
        plants: plants,
        spaces: [balcony],
        shelves: const [],
        events: events,
        schedules: const [],
        fertilizerTypes: const [],
        today: now,
        weather: w,
      );

  test('chỗ có cây: bỏ cây chưa đặt và cây đã chết, theo tên', () {
    final areas = build().areas;
    expect(areas.map((a) => [a.key, a.title, a.plantIds]), [
      ['space:s1', 'Ban công · Hứng mưa', ['c']],
      ['zone:z1', 'Ban công · Mái che', ['a', 'b']],
    ]);
  });

  test('việc theo thời tiết chia theo vùng điều kiện, kèm lời khuyên của loại vùng đó', () {
    final tasks = build(w: weather()).weatherTasks(now);
    expect(tasks.map((t) => [t.area.key, t.text, t.done]), [
      ['space:s1', 'Kiểm tra lỗ thoát', false],
      ['zone:z1', 'Tưới ít hơn', false],
    ]);
    expect(build(w: weather()).fertilizeNote(now), 'Hoãn bón phân: dự báo mưa 48 mm trong 24 giờ tới');
  });

  test('giữa đợt mưa, hôm nay không nhắc: không có việc nhưng vẫn ghi chú hoãn bón', () {
    const quiet = ActiveAdvice(
      ruleId: 'long_rain',
      ruleVersion: 2,
      title: 'Mưa kéo dài',
      reason: 'Mưa 6 ngày liên tiếp, 10/12 đến 15/12',
      remind: false,
      advice: {ZoneCondition.rainExposed: 'Kiểm tra dấu hiệu úng, vàng lá'},
      fertilizeAction: FertilizeAction.postpone,
      fertilizeText: 'Hoãn bón phân',
    );
    final o = build(w: weather(active: const [quiet]));
    expect(o.weatherTasks(now), isEmpty);
    expect(o.fertilizeNote(now), 'Hoãn bón phân: mưa 6 ngày liên tiếp, 10/12 đến 15/12');
  });

  test('đã xác nhận hôm nay thì đánh dấu xong; hôm qua thì chưa', () {
    CareEvent check(DateTime at) => CareEvent(
        id: 'x', type: CareTaskType.check, occurredAt: at, plantIds: const ['a', 'b'], ruleId: 'heavy_rain');
    final today = build(w: weather(), events: [check(now)]).weatherTasks(now);
    expect(today.map((t) => t.done), [false, true]);
    final yesterday = build(w: weather(), events: [check(now.subtract(const Duration(days: 1)))]).weatherTasks(now);
    expect(yesterday.map((t) => t.done), [false, false]);
  });

  test('dự báo cũ hơn 12 giờ hoặc chưa có thì coi như thiếu dữ liệu: không có việc theo thời tiết', () {
    final stale = weather(fetchedAt: now.subtract(const Duration(hours: 13)));
    expect(stale.isUsableAt(now), isFalse);
    expect(build(w: stale).weatherTasks(now), isEmpty);
    expect(build(w: stale).fertilizeNote(now), isNull);
    expect(build().weatherTasks(now), isEmpty);
  });
}
