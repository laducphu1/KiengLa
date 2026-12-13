import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/domain/models/weather.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 12, 17, 5);
  late InMemoryBackend backend;
  late Repositories repos;

  const rain = ActiveAdvice(
    ruleId: 'heavy_rain',
    ruleVersion: 1,
    title: 'Mưa lớn',
    reason: 'Dự báo mưa 48 mm trong 24 giờ tới',
    advice: {
      ZoneCondition.rainExposed: 'Kiểm tra lỗ thoát, bỏ nước đĩa lót',
      ZoneCondition.covered: 'Vẫn tưới theo nhu cầu, lượng ít hơn',
    },
    fertilizeAction: FertilizeAction.postpone,
    fertilizeText: 'Hoãn bón phân',
  );
  WeatherSnapshot snapshot({DateTime? fetchedAt}) => WeatherSnapshot(
        fetchedAt: fetchedAt ?? now.subtract(const Duration(hours: 1)),
        missing: false,
        summary: const WeatherSummary(
            next24hRainMm: 48, next24hTempMaxC: 24, next24hHumidityMinPct: 90, rainDaysAhead: 2),
        active: const [rain],
      );

  setUp(() async {
    backend = InMemoryBackend(initialSettings: const UserSettings(onboardingDone: true));
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
    await repos.spaces.save(const Space(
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
    ));
    for (final (id, x) in [('a', 0.2), ('b', 0.3), ('c', 0.8)]) {
      await repos.plants.save(Plant(
        id: id,
        code: 'KL-$id',
        cultivarName: 'Cây $id',
        purchaseDate: DateTime(2026, 3, 12),
        placement: OnMap(spaceId: 's1', point: NormalizedPoint(x, 0.5)),
      ));
    }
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

  testWidgets('mưa lớn: thẻ thời tiết, việc theo vùng kèm lý do, xác nhận một chạm, ghi chú hoãn bón',
      (tester) async {
    backend.weather.set(City.hue, snapshot());
    await launch(tester);

    expect(find.byKey(const Key('weather-summary')), findsOneWidget);
    expect(find.text('48 mm'), findsOneWidget);
    expect(find.text('Mưa lớn'), findsOneWidget);
    expect(find.text('Dự báo mưa 48 mm trong 24 giờ tới'), findsOneWidget);
    expect(find.text('Kiểm tra lỗ thoát, bỏ nước đĩa lót'), findsOneWidget);
    expect(find.text('Ban công · Hứng mưa · 1 cây'), findsOneWidget);
    expect(find.text('Ban công · Mái che · 2 cây'), findsOneWidget);
    await tester.tap(find.byKey(const Key('weather-done-heavy_rain|zone:z1')));
    await tester.pumpAndSettle();
    final e = (await repos.careEvents.watchAll().first).single;
    expect(e.type, CareTaskType.check);
    expect(e.plantIds, unorderedEquals(['a', 'b']));
    expect(e.ruleId, 'heavy_rain');
    expect(e.source, CareEventSource.digest);
    expect(e.note, 'Vẫn tưới theo nhu cầu, lượng ít hơn');
    expect(find.byKey(const Key('weather-task-done')), findsOneWidget);
    expect(find.byKey(const Key('weather-done-heavy_rain|space:s1')), findsOneWidget);

    // Mọi cây chưa bón lần nào nên đang đến hạn: phần bón phân có ghi chú hoãn.
    await tester.scrollUntilVisible(find.byKey(const Key('fertilize-note')), 300);
    expect(find.text('Hoãn bón phân: dự báo mưa 48 mm trong 24 giờ tới'), findsOneWidget);
  });

  testWidgets('giữa đợt mưa kéo dài, hôm nay không nhắc: thẻ thời tiết vẫn cho biết, không có việc',
      (tester) async {
    backend.weather.set(
      City.hue,
      WeatherSnapshot(
        fetchedAt: now.subtract(const Duration(hours: 1)),
        missing: false,
        summary: const WeatherSummary(
            next24hRainMm: 20, next24hTempMaxC: 24, next24hHumidityMinPct: 92, rainDaysAhead: 3),
        active: const [
          ActiveAdvice(
            ruleId: 'long_rain',
            ruleVersion: 2,
            title: 'Mưa kéo dài',
            reason: 'Mưa 6 ngày liên tiếp, 10/12 đến 15/12',
            remind: false,
            advice: {ZoneCondition.rainExposed: 'Kiểm tra dấu hiệu úng, vàng lá'},
            fertilizeAction: FertilizeAction.postpone,
            fertilizeText: 'Hoãn bón phân',
          ),
        ],
      ),
    );
    await launch(tester);
    expect(find.text('Đang trong đợt mưa kéo dài'), findsOneWidget);
    expect(find.text('Mưa 6 ngày liên tiếp, 10/12 đến 15/12. Hôm nay không có việc thêm.'), findsOneWidget);
    expect(find.text('Theo thời tiết'), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('fertilize-note')), 300);
  });

  testWidgets('thiếu dữ liệu hoặc dự báo quá cũ: báo rõ, việc theo lịch vẫn hiện (FR4.6)', (tester) async {
    await launch(tester);
    expect(find.byKey(const Key('weather-missing')), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('3 cây đến hạn'), 300);
    await tester.scrollUntilVisible(find.byKey(const Key('weather-missing')), -300);

    backend.weather.set(City.hue, snapshot(fetchedAt: now.subtract(const Duration(hours: 13))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weather-missing')), findsOneWidget);
    expect(find.textContaining('cập nhật lần cuối lúc 04:05'), findsOneWidget);
    expect(find.text('Theo thời tiết'), findsNothing);
    expect(find.byKey(const Key('fertilize-note')), findsNothing);
  });

  testWidgets('mời bật thông báo một lần; bật xong thì ẩn', (tester) async {
    await launch(tester);
    expect(find.text('Nhận bản tin lúc 17:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('enable-notifications')));
    await tester.pumpAndSettle();
    expect(backend.notifications.enableCalls, 1);
    expect(find.byKey(const Key('notification-prompt')), findsNothing);
  });

  testWidgets('chạm thông báo bản tin khi đang ở trang khác thì mở Hôm nay', (tester) async {
    backend.notifications.granted = true;
    await launch(tester);
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cây a'));
    await tester.pumpAndSettle();
    expect(find.textContaining('KL-a ·'), findsOneWidget);

    backend.notifications.open();
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay')), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('Cài đặt: đổi giờ bản tin và thành phố; thành phố chưa có quy tắc thì báo', (tester) async {
    backend.notifications.granted = true;
    backend.weather.set(City.hue, snapshot());
    await launch(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Đang bật'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-city')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đà Nẵng'));
    await tester.pumpAndSettle();
    expect((await repos.settings.watch().first).city, City.daNang);

    await tester.tap(find.byIcon(Icons.wb_sunny_outlined));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa có lời khuyên thời tiết cho Đà Nẵng'), findsOneWidget);
    expect(find.text('Theo thời tiết'), findsNothing, reason: 'thời tiết Huế không áp cho Đà Nẵng');
  });

  testWidgets('Cài đặt: thông báo bị từ chối thì có thẻ hướng dẫn; đổi chu kỳ bón mặc định', (tester) async {
    backend.notifications.granted = false;
    await repos.careEvents.save(CareEvent(
      id: 'e',
      type: CareTaskType.fertilize,
      occurredAt: DateTime.now().subtract(const Duration(days: 10)),
      plantIds: const ['a', 'b', 'c'],
    ));
    await launch(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications-off')), findsOneWidget);
    expect(find.text('Đang tắt'), findsOneWidget);
    expect(find.text('Bản tin 17:00 · Huế · 3 cây'), findsOneWidget);
    expect(find.text('Hôm nay chưa có việc, nên chưa có bản tin.'), findsOneWidget,
        reason: 'bón 10 ngày trước, chu kỳ 14 ngày');
    // Kênh native trả lời không mở được: báo cách tự mở.
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('kiengla/system'), (c) async {
      calls.add(c.method);
      return false;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kiengla/system'), null));
    await tester.tap(find.byKey(const Key('open-phone-settings')));
    await tester.pumpAndSettle();
    expect(calls, ['openAppSettings']);
    expect(find.textContaining('Cài đặt › Kiểng lá › Thông báo'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('settings-default-interval')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('14 ngày'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-default-interval')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('interval-inherit')), findsNothing);
    await tester.tap(find.byKey(const Key('interval-7')));
    await tester.tap(find.byKey(const Key('interval-save')));
    await tester.pumpAndSettle();

    expect((await repos.settings.watch().first).defaultFertilizeDays, 7);
    expect(find.text('7 ngày'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('footer-Bản tin hằng ngày')), -200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Hôm nay: 3 cây đến hạn bón.'), findsOneWidget, reason: 'chu kỳ 7 ngày: quá hạn');
  });
}
