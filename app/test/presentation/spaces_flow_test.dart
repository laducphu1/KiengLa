import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';
import 'package:kieng_la/presentation/spaces/space_map.dart';

import 'fakes.dart';

Finder _appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

void main() {
  late InMemoryBackend backend;
  late Repositories repos;

  Future<void> setUpBackend({bool onboarded = true}) async {
    backend = InMemoryBackend(initialSettings: UserSettings(onboardingDone: onboarded));
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
  }

  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KiengLaApp(
      env: AppEnv.dev,
      backend: backend,
      photoPicker: FakePhotoPicker(),
      photoProcessor: FakePhotoProcessor(),
    ));
    await tester.pumpAndSettle();
  }

  Future<Plant> plant(String id, String name) async {
    final path = await repos.photos.savePlantPhoto(id, main: tinyPng, thumb: tinyPng);
    final p = Plant(
        id: id, code: id, cultivarName: name, purchaseDate: DateTime(2026, 3, 12), photoPath: path);
    await repos.plants.save(p);
    return p;
  }

  Future<Plant> reload(String id) async =>
      (await repos.plants.watchAll().first).firstWhere((p) => p.id == id);

  /// Kéo từ [from] đến [to] qua nhiều bước, như ngón tay thật.
  Future<void> dragBetween(WidgetTester tester, Offset from, Offset to) async {
    final g = await tester.startGesture(from);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  group('S6 thiết lập lần đầu', () {
    testWidgets('đi hết các bước: thành phố, giờ, không gian, vẽ mái che', (tester) async {
      await setUpBackend(onboarded: false);
      await launch(tester);
      expect(_appBarTitle('Bạn trồng cây ở đâu?'), findsOneWidget);
      expect(find.text('Bỏ qua'), findsNothing, reason: 'thành phố là bước bắt buộc');

      await tester.tap(find.text('Tiếp'));
      await tester.pumpAndSettle();
      expect(find.text('17:00'), findsOneWidget);
      await tester.tap(find.text('Tiếp'));
      await tester.pumpAndSettle();

      expect(_appBarTitle('Không gian đầu tiên'), findsOneWidget);
      await tester.tap(find.text('Tạo'));
      await tester.pumpAndSettle();

      expect(_appBarTitle('Vẽ phần có mái che'), findsOneWidget);
      final map = tester.getRect(find.byKey(const Key('zone-editor')));
      await dragBetween(tester, map.topLeft + const Offset(4, 4), map.center);
      expect(find.text('Mái che'), findsOneWidget);

      await tester.tap(find.text('Tiếp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();

      expect(_appBarTitle('Hôm nay'), findsOneWidget);
      final settings = await repos.settings.watch().first;
      expect(settings.onboardingDone, isTrue);
      expect(settings.city, City.hue);
      final space = (await repos.spaces.watchAll().first).single;
      expect(space.name, 'Ban công');
      expect(space.defaultCondition, ZoneCondition.rainExposed);
      expect(space.zones.single.condition, ZoneCondition.covered);
      // Góc vùng ở đúng chỗ bắt đầu kéo (sát góc trên trái), không lệch theo
      // ngưỡng kéo.
      expect(space.zones.single.rect.left, lessThan(0.03));
      expect(space.zones.single.rect.top, lessThan(0.05));
    });

    testWidgets('bỏ qua tạo không gian thì bỏ luôn bước vẽ vùng', (tester) async {
      await setUpBackend(onboarded: false);
      await launch(tester);
      await tester.tap(find.text('Tiếp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 5/5'), findsOneWidget);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(await repos.spaces.watchAll().first, isEmpty);
      expect(_appBarTitle('Hôm nay'), findsOneWidget);
    });
  });

  group('S4 không gian', () {
    Future<void> seedBalcony() => repos.spaces.save(const Space(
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

    Future<void> openSpaces(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.map_outlined));
      await tester.pumpAndSettle();
    }

    testWidgets('chưa có không gian: tạo không gian mới', (tester) async {
      await setUpBackend();
      await launch(tester);
      await openSpaces(tester);
      await tester.tap(find.text('Tạo không gian'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('space-name')), 'Sân thượng');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Sân thượng'), findsOneWidget);
      expect(find.byType(SpaceMap), findsOneWidget);
    });

    testWidgets('kéo cây từ khay lên vùng mái che; hồ sơ cây ghi đúng vị trí',
        (tester) async {
      await setUpBackend();
      await seedBalcony();
      await plant('p1', 'Anthurium');
      await launch(tester);
      await openSpaces(tester);
      expect(find.text('Chưa đặt · 1 cây'), findsOneWidget);

      final map = tester.getRect(find.byType(SpaceMap));
      final target = Offset(map.left + map.width * 0.25, map.center.dy); // nửa trái = mái che
      await dragBetween(tester, tester.getCenter(find.byKey(const Key('tray-p1'))), target);

      final placed = (await reload('p1')).placement as OnMap;
      expect(placed.spaceId, 's1');
      expect(placed.point.x, closeTo(0.25, 0.05));
      expect(find.text('Chưa đặt · 0 cây'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pot-p1')));
      await tester.pumpAndSettle();
      expect(find.text('Ban công · Mái che'), findsOneWidget);
    });

    testWidgets('vẽ vùng mới: chọn loại có mô tả; đổi loại vùng bằng nút chọn',
        (tester) async {
      await setUpBackend();
      await seedBalcony();
      await launch(tester);
      await openSpaces(tester);
      expect(find.text('Ban công · 0 cây'), findsOneWidget);

      await tester.tap(find.text('Vẽ vùng'));
      await tester.pumpAndSettle();
      final map = tester.getRect(find.byKey(const Key('zone-editor')));
      await dragBetween(tester, map.topLeft + Offset(map.width * 0.6, map.height * 0.1),
          map.topLeft + Offset(map.width * 0.9, map.height * 0.6));
      expect(find.text('Vùng này là'), findsOneWidget);
      expect(find.text('Mưa rơi thẳng vào chậu'), findsOneWidget);
      await tester.tap(find.byKey(const Key('zone-pick-indoor')));
      await tester.pumpAndSettle();
      var space = (await repos.spaces.watchAll().first).single;
      expect(space.zones.map((z) => z.condition), [ZoneCondition.covered, ZoneCondition.indoor]);
      expect(find.descendant(of: find.byKey(const Key('legend-indoor')), matching: find.text('0 cây')),
          findsOneWidget);

      // Chạm vùng Trong nhà vừa vẽ, đổi sang Hứng mưa.
      await tester.tapAt(map.topLeft + Offset(map.width * 0.75, map.height * 0.3));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byKey(const Key('zone-condition')), matching: find.text('Hứng mưa')));
      await tester.pumpAndSettle();
      space = (await repos.spaces.watchAll().first).single;
      expect(space.zones.last.condition, ZoneCondition.rainExposed);
    });

    testWidgets('thêm kệ, xếp cây vào tầng dưới cùng, xoá kệ thì cây về khay',
        (tester) async {
      await setUpBackend();
      await seedBalcony();
      await plant('p1', 'Anthurium');
      await launch(tester);
      await openSpaces(tester);

      await tester.tap(find.byKey(const Key('add-shelf')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('shelf-name')), 'Kệ sắt');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('3 tầng · 0 cây'), findsOneWidget);

      await tester.tap(find.text('Kệ sắt'));
      await tester.pumpAndSettle();
      expect(find.text('Tầng 3 (trên cùng)'), findsOneWidget);
      expect(find.text('Tầng 1 (dưới cùng)'), findsOneWidget);
      // Kệ đặt ở giữa sơ đồ (x = 0.5) nằm trên mép vùng mái che.
      expect(find.textContaining('Vùng Mái che'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-to-tier-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anthurium'));
      await tester.pumpAndSettle();
      expect((await reload('p1')).placement,
          isA<OnShelf>().having((s) => s.tier, 'tier', 0));

      await tester.tap(find.byKey(const Key('shelf-plant-p1')));
      await tester.pumpAndSettle();
      expect(find.text('Kệ sắt, tầng 1 · Ban công · Mái che'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Xoá kệ'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
      await tester.pumpAndSettle();
      expect((await reload('p1')).placement, const Unplaced());
      expect(find.text('Chưa đặt · 1 cây'), findsOneWidget);
    });
  });
}
