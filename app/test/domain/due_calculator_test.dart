import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/due_calculator.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/plant.dart';

void main() {
  const calc = DueCalculator();
  final today = DateTime(2026, 12, 11, 17, 0);

  Plant plant(String id, {PlantStatus status = PlantStatus.alive}) => Plant(
        id: id,
        code: 'KL-0001',
        cultivarName: 'Anthurium',
        purchaseDate: DateTime(2026, 1, 1),
        status: status,
      );

  CareEvent fertilized(String id, DateTime at, List<String> plantIds) =>
      CareEvent(
        id: id,
        type: CareTaskType.fertilize,
        occurredAt: at,
        plantIds: plantIds,
      );

  List<DueTask> run({
    required List<Plant> plants,
    List<CareEvent> events = const [],
    List<CareSchedule> schedules = const [],
    Map<String, String> zones = const {},
    CareTaskType type = CareTaskType.fertilize,
  }) =>
      calc.dueTasks(
        taskType: type,
        plants: plants,
        events: events,
        schedules: schedules,
        zoneIdOf: (p) => zones[p.id],
        today: today,
      );

  test('chưa bón lần nào thì đến hạn hôm nay', () {
    final due = run(plants: [plant('a')]);
    expect(due.single.daysOverdue, 0);
    expect(due.single.lastDoneAt, isNull);
    expect(due.single.dueDate, DateTime(2026, 12, 11));
  });

  test('mặc định 14 ngày: bón 13 ngày trước thì chưa đến hạn', () {
    final due = run(
        plants: [plant('a')],
        events: [fertilized('e', DateTime(2026, 11, 28, 18), ['a'])]);
    expect(due, isEmpty);
  });

  test('bón 16 ngày trước thì quá hạn 2 ngày', () {
    final due = run(
        plants: [plant('a')],
        events: [fertilized('e', DateTime(2026, 11, 25, 7), ['a'])]);
    expect(due.single.daysOverdue, 2);
  });

  test('lấy lần bón gần nhất, kể cả khi bản ghi theo vùng có nhiều cây', () {
    final due = run(plants: [
      plant('a'),
      plant('b'),
    ], events: [
      fertilized('old', DateTime(2026, 11, 1), ['a', 'b']),
      fertilized('new', DateTime(2026, 12, 5), ['a']),
    ]);
    expect(due.map((d) => d.plantId), ['b']);
  });

  test('lịch của cây thắng lịch của vùng, lịch của vùng thắng mặc định', () {
    final events = [
      fertilized('e', DateTime(2026, 12, 4), ['a', 'b', 'c'])
    ]; // 7 ngày trước
    final due = run(
      plants: [plant('a'), plant('b'), plant('c')],
      events: events,
      zones: {'a': 'z', 'b': 'z'},
      schedules: const [
        CareSchedule(
            id: 's1',
            taskType: CareTaskType.fertilize,
            intervalDays: 30,
            target: PlantTarget('a')),
        CareSchedule(
            id: 's2',
            taskType: CareTaskType.fertilize,
            intervalDays: 7,
            target: ZoneTarget('z')),
      ],
    );
    // a: 30 ngày (chưa đến hạn); b: 7 ngày theo vùng (đến hạn); c: 14 mặc định.
    expect(due.map((d) => d.plantId), ['b']);
  });

  test('bỏ qua cây đã chết hoặc đã cho', () {
    final due = run(plants: [
      plant('dead', status: PlantStatus.dead),
      plant('gone', status: PlantStatus.givenAway),
    ]);
    expect(due, isEmpty);
  });

  test('việc không có mặc định chỉ tính khi có lịch', () {
    expect(run(plants: [plant('a')], type: CareTaskType.water), isEmpty);
    final due = run(
      plants: [plant('a')],
      type: CareTaskType.water,
      schedules: const [
        CareSchedule(
            id: 'w',
            taskType: CareTaskType.water,
            intervalDays: 2,
            target: PlantTarget('a')),
      ],
    );
    expect(due.single.taskType, CareTaskType.water);
  });

  test('sắp xếp: quá hạn lâu nhất lên đầu', () {
    final due = run(plants: [
      plant('a'),
      plant('b'),
    ], events: [
      fertilized('ea', DateTime(2026, 11, 26), ['a']), // quá hạn 1
      fertilized('eb', DateTime(2026, 11, 20), ['b']), // quá hạn 7
    ]);
    expect(due.map((d) => d.plantId), ['b', 'a']);
  });
}
