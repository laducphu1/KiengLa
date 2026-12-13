import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 12, 17, 30);
  late InMemoryBackend backend;
  late Repositories repos;

  setUp(() async {
    backend = InMemoryBackend(initialSettings: const UserSettings(onboardingDone: true));
    // Đã bật thông báo: màn Hôm nay không còn thẻ mời bật ở trên cùng.
    backend.notifications.granted = true;
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
    await repos.spaces.save(const Space(
      id: 's1',
      name: 'Ban công',
      defaultCondition: ZoneCondition.rainExposed,
      shape: SpaceShape.wide,
      zones: [
        Zone(
          id: 'z1',
          name: 'Mái che',
          condition: ZoneCondition.covered,
          rect: NormalizedRect(left: 0, top: 0, width: 0.5, height: 1),
        ),
      ],
    ));
    Future<void> plant(String id, String name, PlantPlacement placement) async {
      final path = await repos.photos.savePlantPhoto(id, main: tinyPng, thumb: tinyPng);
      await repos.plants.save(Plant(
        id: id,
        code: 'KL-$id',
        cultivarName: name,
        purchaseDate: DateTime(2026, 3, 12),
        photoPath: path,
        placement: placement,
      ));
    }

    await plant('a', 'Anthurium clarinervium', const OnMap(spaceId: 's1', point: NormalizedPoint(0.2, 0.3)));
    await plant('b', 'Philodendron gloriosum', const OnMap(spaceId: 's1', point: NormalizedPoint(0.3, 0.6)));
    await plant('c', 'Monstera adansonii', const Unplaced());
  });

  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KiengLaApp(
      env: AppEnv.dev,
      backend: backend,
      photoPicker: FakePhotoPicker(),
      photoProcessor: FakePhotoProcessor(),
      clock: () => now,
    ));
    await tester.pumpAndSettle();
  }

  Future<List<CareEvent>> events() => repos.careEvents.watchAll().first;

  /// Danh sách cuộn của trang hồ sơ cây (trang Hôm nay vẫn nằm bên dưới).
  // Trang hồ sơ dựng hết một lần (không lười) nên scrollUntilVisible không cuộn;
  // đưa phần tử ra giữa màn để không bị thanh trên ghim che.
  Future<void> reveal(WidgetTester tester, Finder f) async {
    await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
    await tester.pumpAndSettle();
  }


  testWidgets('Hôm nay: một chạm xong cả nhóm tạo MỘT bản ghi; Hoàn tác đưa việc trở lại',
      (tester) async {
    await launch(tester);
    expect(find.textContaining('3 cây đến hạn'), findsOneWidget);
    expect(find.text('Ban công · Mái che'), findsOneWidget);
    expect(find.text('Chưa đặt chỗ'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('done-group-zone:z1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('done-group-zone:z1')));
    await tester.pumpAndSettle();

    final logged = await events();
    expect(logged, hasLength(1));
    expect(logged.single.type, CareTaskType.fertilize);
    expect(logged.single.plantIds, unorderedEquals(['a', 'b']));
    expect(logged.single.occurredAt, now);
    expect(find.byKey(const Key('task-a')), findsNothing);
    expect(find.textContaining('1 cây đến hạn'), findsOneWidget);
    expect(find.text('Đã làm hôm nay'), findsOneWidget);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(await events(), isEmpty);
    expect(find.byKey(const Key('task-a')), findsOneWidget);
    expect(find.textContaining('3 cây đến hạn'), findsOneWidget);
  });

  testWidgets('thông báo Hoàn tác tự tắt sau 5 giây', (tester) async {
    await launch(tester);
    await tester.ensureVisible(find.byKey(const Key('done-c')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('done-c')));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn tác'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn tác'), findsNothing);
    expect(await events(), hasLength(1), reason: 'hết thời gian thì bản ghi được giữ');
  });

  testWidgets('giữ lâu nút Xong: tạo loại phân, ghi bù hôm qua; lần sau tự dùng loại đó',
      (tester) async {
    await launch(tester);
    await tester.ensureVisible(find.byKey(const Key('done-c')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('done-c')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-fertilizer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'NPK 20-20-20');
    await tester.pump();
    await tester.tap(find.byKey(const Key('name-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hôm qua'));
    await tester.pumpAndSettle();
    expect(find.text('Ghi bù ngày 11/12/2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('log-confirm')));
    await tester.pumpAndSettle();

    final first = (await events()).single;
    expect(first.plantIds, ['c']);
    expect(first.occurredAt, DateTime(2026, 12, 11, 17, 30));
    final npk = (await repos.fertilizerTypes.watchAll().first).single;
    expect(first.fertilizerTypeId, npk.id);
    expect(find.textContaining('ngày 11/12/2026 · NPK 20-20-20'), findsOneWidget);
    expect(find.textContaining('cây đến hạn · NPK 20-20-20'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('done-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('done-a')));
    await tester.pumpAndSettle();
    final second = (await events()).firstWhere((e) => e.plantIds.contains('a'));
    expect(second.fertilizerTypeId, npk.id);
  });

  testWidgets('hồ sơ cây: ghi nhanh, nhật ký mới nhất trước, đổi chu kỳ riêng', (tester) async {
    await repos.careEvents.save(CareEvent(
      id: 'old',
      type: CareTaskType.fertilize,
      occurredAt: DateTime(2026, 11, 20, 17),
      plantIds: const ['a', 'b'],
    ));
    await launch(tester);
    await tester.tap(find.byKey(const Key('task-a')));
    await tester.pumpAndSettle();

    expect(find.text('Mỗi 14 ngày · mặc định'), findsOneWidget);
    expect(find.text('Quá hạn 8 ngày'), findsOneWidget);
    expect(find.text('Lần gần nhất 20/11'), findsOneWidget);

    await reveal(tester, find.byKey(const Key('log-water')));
    await tester.tap(find.byKey(const Key('log-water')));
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi tưới cho Anthurium clarinervium'), findsOneWidget);

    await reveal(tester, find.byKey(const Key('journal-old')));
    final tiles = find.byWidgetPredicate((w) => w is InkWell && '${w.key}'.contains('journal-'));
    final keys = tester.widgetList<InkWell>(tiles).map((t) => '${t.key}').toList();
    expect(keys.last, contains('journal-old'), reason: 'mới nhất ở trên');
    expect(find.textContaining('cùng 1 cây khác'), findsOneWidget);

    expect(find.text('Tháng 12/2026'), findsOneWidget);
    expect(find.text('Tháng 11/2026'), findsOneWidget);

    // Giữ lâu một ghi chép để xoá; huỷ thì còn nguyên.
    await tester.longPress(find.byKey(const Key('journal-old')));
    await tester.pumpAndSettle();
    expect(find.textContaining('xoá cho cả 2 cây'), findsOneWidget);
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-old')), findsOneWidget);

    await reveal(tester, find.byKey(const Key('fertilize-interval')));
    await tester.tap(find.byKey(const Key('fertilize-interval')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interval-7')));
    await tester.tap(find.byKey(const Key('interval-save')));
    await tester.pumpAndSettle();
    expect(find.text('Mỗi 7 ngày · riêng cây này'), findsOneWidget);
    final schedule = (await repos.schedules.watchAll().first).single;
    expect(schedule.id, 'fertilize-plant-a');
    expect(schedule.intervalDays, 7);

    // Bỏ lịch riêng thì quay về mặc định.
    await tester.tap(find.byKey(const Key('fertilize-interval')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interval-inherit')));
    await tester.tap(find.byKey(const Key('interval-save')));
    await tester.pumpAndSettle();
    expect(await repos.schedules.watchAll().first, isEmpty);
  });

  testWidgets('cây quá hạn có dấu trên thẻ bộ sưu tập và trên sơ đồ', (tester) async {
    await repos.careEvents.save(CareEvent(
      id: 'old',
      type: CareTaskType.fertilize,
      occurredAt: DateTime(2026, 11, 20, 17),
      plantIds: const ['a'],
    ));
    await repos.careEvents.save(CareEvent(
      id: 'recent',
      type: CareTaskType.fertilize,
      occurredAt: DateTime(2026, 12, 10, 17),
      plantIds: const ['b'],
    ));
    await launch(tester);

    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-overdue-a')), findsOneWidget);
    expect(find.text('Quá hạn 8 ngày'), findsOneWidget);
    expect(find.byKey(const Key('card-overdue-b')), findsNothing);
    expect(find.byKey(const Key('card-overdue-c')), findsNothing, reason: 'chưa bón lần nào chỉ là đến hạn');

    await tester.tap(find.byIcon(Icons.map_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('overdue-a')), findsOneWidget);
    expect(find.byKey(const Key('overdue-b')), findsNothing);
  });

  testWidgets('sơ đồ: chạm vùng để ghi bón cho cả vùng và đặt chu kỳ vùng', (tester) async {
    await launch(tester);
    await tester.tap(find.byIcon(Icons.map_outlined));
    await tester.pumpAndSettle();
    // Chú giải ghi số cây theo loại vùng.
    expect(find.descendant(of: find.byKey(const Key('legend-covered')), matching: find.text('2 cây')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('legend-indoor')), matching: find.text('chưa vẽ')),
        findsOneWidget);
    await tester.tap(find.text('Vẽ vùng'));
    await tester.pumpAndSettle();

    final editor = tester.getRect(find.byKey(const Key('zone-editor')));
    await tester.tapAt(editor.topLeft + Offset(editor.width * 0.1, editor.height * 0.9));
    await tester.pumpAndSettle();
    expect(find.text('2 cây trong vùng'), findsOneWidget);
    expect(find.text('2 cây, tính là bón hôm nay'), findsOneWidget);
    await tester.tap(find.byKey(const Key('zone-fertilize')));
    await tester.pumpAndSettle();
    expect((await events()).single.plantIds, unorderedEquals(['a', 'b']));

    // Chạm mục chú giải "Mái che" (chỉ có một vùng loại này) cũng mở vùng.
    await tester.tap(find.byKey(const Key('legend-covered')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('zone-interval')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interval-10')));
    await tester.tap(find.byKey(const Key('interval-save')));
    await tester.pumpAndSettle();
    final schedule = (await repos.schedules.watchAll().first).single;
    expect(schedule.target, const ZoneTarget('z1'));
    expect(schedule.intervalDays, 10);
  });

  testWidgets('Cài đặt: thêm và đổi tên loại phân', (tester) async {
    await launch(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có loại nào'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-fertilizers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-fertilizer-type')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Trùn quế');
    await tester.pump();
    await tester.tap(find.byKey(const Key('name-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trùn quế'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Phân trùn quế');
    await tester.pump();
    await tester.tap(find.byKey(const Key('name-save')));
    await tester.pumpAndSettle();
    expect(find.text('Phân trùn quế'), findsOneWidget);
    expect((await repos.fertilizerTypes.watchAll().first).single.name, 'Phân trùn quế');
  });
}
