import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/care_overview.dart';
import 'package:kieng_la/domain/logic/dates.dart';
import 'package:kieng_la/domain/logic/due_calculator.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/space.dart';

void main() {
  final today = DateTime(2026, 12, 12, 17, 30);

  // Ban công: nửa trái là vùng mái che, phần còn lại hứng mưa.
  const balcony = Space(
    id: 's1',
    name: 'Ban công',
    defaultCondition: ZoneCondition.rainExposed,
    zones: [
      Zone(
        id: 'z1',
        name: 'Mái che',
        condition: ZoneCondition.covered,
        rect: NormalizedRect(left: 0, top: 0, width: 0.5, height: 1),
      ),
    ],
  );
  const shelf = Shelf(
      id: 'k1', spaceId: 's1', name: 'Kệ sắt', position: NormalizedPoint(0.2, 0.5), tierCount: 3);

  Plant plant(String id, PlantPlacement placement, {PlantStatus status = PlantStatus.alive}) => Plant(
        id: id,
        code: 'KL-$id',
        cultivarName: 'Cây $id',
        purchaseDate: DateTime(2026, 1, 1),
        placement: placement,
        status: status,
      );

  final covered = plant('a', const OnMap(spaceId: 's1', point: NormalizedPoint(0.1, 0.1)));
  final onShelf = plant('b', const OnShelf(shelfId: 'k1', tier: 0, order: 0));
  final rain = plant('c', const OnMap(spaceId: 's1', point: NormalizedPoint(0.8, 0.5)));
  final loose = plant('d', const Unplaced());
  final dead = plant('e', const Unplaced(), status: PlantStatus.dead);

  CareEvent event(String id, CareTaskType type, DateTime at, List<String> ids, {String? fert}) =>
      CareEvent(id: id, type: type, occurredAt: at, plantIds: ids, fertilizerTypeId: fert);

  CareOverview build({
    List<CareEvent> events = const [],
    List<CareSchedule> schedules = const [],
    List<FertilizerType> types = const [],
  }) =>
      CareOverview(
        plants: [covered, onShelf, rain, loose, dead],
        spaces: [balcony],
        shelves: [shelf],
        events: events,
        schedules: schedules,
        fertilizerTypes: types,
        today: today,
      );

  test('chưa bón lần nào: mọi cây đang nuôi đến hạn, gom theo chỗ đặt', () {
    final o = build();
    expect(o.dueFertilize.map((t) => t.plantId), ['a', 'b', 'c', 'd']);
    final groups = o.dueGroups;
    expect(groups.map((g) => g.title), ['Ban công · Hứng mưa', 'Ban công · Mái che', 'Chưa đặt chỗ']);
    // Cây trên kệ thuộc vùng của vị trí kệ.
    expect(groups[1].plantIds, ['a', 'b']);
    expect(groups[1].zoneId, 'z1');
    expect(groups.last.key, 'none', reason: 'nhóm chưa đặt chỗ luôn ở cuối');
  });

  test('nhóm quá hạn lâu hơn lên trước; đánh dấu quá hạn không tính đến hạn hôm nay', () {
    final o = build(events: [
      event('1', CareTaskType.fertilize, DateTime(2026, 11, 25), ['c']), // quá hạn 3 ngày
      event('2', CareTaskType.fertilize, DateTime(2026, 11, 28), ['a', 'b']), // đến hạn hôm nay
      event('3', CareTaskType.fertilize, DateTime(2026, 12, 10), ['d']), // còn 12 ngày
    ]);
    expect(o.dueGroups.map((g) => g.title), ['Ban công · Hứng mưa', 'Ban công · Mái che']);
    expect(o.overduePlantIds, {'c'});
    expect(o.overdueOnShelf('k1'), 0);
    // Lần tới chỉ tính các cây chưa đến hạn.
    expect(o.nextFertilize, (date: DateTime(2026, 12, 24), count: 1));
  });

  test('không còn việc thì báo lần bón tới gần nhất và số cây', () {
    final o = build(events: [
      event('1', CareTaskType.fertilize, DateTime(2026, 12, 10), ['a', 'b']),
      event('2', CareTaskType.fertilize, DateTime(2026, 12, 11), ['c', 'd']),
    ]);
    expect(o.dueGroups, isEmpty);
    expect(o.nextFertilize, (date: DateTime(2026, 12, 24), count: 2));
  });

  test('lịch riêng của cây thắng lịch vùng; lịch vùng thắng mặc định', () {
    final o = build(
      events: [event('1', CareTaskType.fertilize, DateTime(2026, 12, 2), ['a', 'b', 'c'])],
      schedules: const [
        CareSchedule(id: 'x', taskType: CareTaskType.fertilize, intervalDays: 7, target: ZoneTarget('z1')),
        CareSchedule(id: 'y', taskType: CareTaskType.fertilize, intervalDays: 30, target: PlantTarget('b')),
      ],
    );
    expect(o.fertilize['a']!.source, IntervalSource.zone);
    expect(o.fertilize['a']!.daysOverdue, 3);
    expect(o.fertilize['b']!.source, IntervalSource.plant);
    expect(o.fertilize['b']!.isDue, isFalse);
    expect(o.fertilize['c']!.source, IntervalSource.defaults);
    expect(o.overdueOnShelf('k1'), 0);
    expect(o.zoneInterval('z1'), 7);
    expect(o.zoneIdOf('b'), 'z1');
  });

  test('nhật ký của cây: mới nhất trước, gồm cả bản ghi theo nhóm', () {
    final o = build(events: [
      event('1', CareTaskType.water, DateTime(2026, 12, 1), ['a']),
      event('2', CareTaskType.fertilize, DateTime(2026, 12, 10), ['a', 'b']),
      event('3', CareTaskType.note, DateTime(2026, 12, 5), ['b']),
    ]);
    expect(o.journalFor('a').map((e) => e.id), ['2', '1']);
    expect(o.journalFor('b').map((e) => e.id), ['2', '3']);
  });

  test('loại phân mặc định là loại của lần bón gần nhất còn tồn tại', () {
    const npk = FertilizerType(id: 'f1', name: 'NPK');
    const worm = FertilizerType(id: 'f2', name: 'Trùn quế');
    final events = [
      event('1', CareTaskType.fertilize, DateTime(2026, 12, 1), ['a'], fert: 'f1'),
      event('2', CareTaskType.fertilize, DateTime(2026, 12, 5), ['a'], fert: 'f2'),
      event('3', CareTaskType.fertilize, DateTime(2026, 12, 8), ['a']), // không ghi loại
    ];
    expect(build(events: events, types: [npk, worm]).lastFertilizer, worm);
    // Loại gần nhất đã bị xoá thì lùi về loại trước đó.
    expect(build(events: events, types: [npk]).lastFertilizer, npk);
    expect(build(events: events).lastFertilizer, isNull);
  });

  test('việc đã làm hôm nay bỏ bản ghi không gắn cây (bản ghi thử M0)', () {
    final o = build(events: [
      event('1', CareTaskType.fertilize, DateTime(2026, 12, 12, 17, 5), ['a', 'b']),
      event('2', CareTaskType.note, DateTime(2026, 12, 12, 9), const []),
      event('3', CareTaskType.water, DateTime(2026, 12, 11, 17), ['a']),
    ]);
    expect(o.doneToday.map((e) => e.id), ['1']);
  });

  test('cây trên kệ quá hạn được đếm cho kệ', () {
    final o = build(events: [event('1', CareTaskType.fertilize, DateTime(2026, 11, 1), ['a', 'b', 'c', 'd'])]);
    expect(o.overdueOnShelf('k1'), 1);
    expect(o.overduePlantIds, {'a', 'b', 'c', 'd'});
  });

  test('ghi bù giữ giờ phút hiện tại trên ngày đã chọn; không ghi vào tương lai', () {
    expect(occurredAtFor(DateTime(2026, 12, 10), today), DateTime(2026, 12, 10, 17, 30));
    expect(occurredAtFor(DateTime(2026, 12, 12), today), today);
    expect(occurredAtFor(DateTime(2026, 12, 20), today), today);
  });

  test('ID lịch cố định theo đích, để đặt lại không sinh bản trùng', () {
    expect(scheduleIdFor(CareTaskType.fertilize, const PlantTarget('a')), 'fertilize-plant-a');
    expect(scheduleIdFor(CareTaskType.fertilize, const ZoneTarget('z1')), 'fertilize-zone-z1');
  });
}
