import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';

import 'fakes.dart';

Finder _appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

/// Bỏ qua màn thiết lập lần đầu để test đi thẳng vào các tab.
const onboarded = UserSettings(onboardingDone: true);

void main() {
  late InMemoryBackend backend;
  late Repositories repos;

  setUp(() async {
    backend = InMemoryBackend(initialSettings: onboarded);
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
  });

  Future<void> seed(List<(String code, String name)> plants) async {
    for (final (code, name) in plants) {
      final path = await repos.photos.savePlantPhoto(code, main: tinyPng, thumb: tinyPng);
      await repos.plants.save(Plant(
        id: code,
        code: code,
        cultivarName: name,
        purchaseDate: DateTime(2026, 3, 12),
        photoPath: path,
      ));
    }
  }

  Future<void> launch(WidgetTester tester) async {
    // Kích thước một chiếc điện thoại thường (điểm logic 390x844).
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

  Future<void> openCollection(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('thêm cây từ nút +: ảnh, tên dòng, Lưu, rồi thấy trong bộ sưu tập',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Thêm cây'), findsOneWidget);

    final save = find.byKey(const Key('save'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull,
        reason: 'chưa có ảnh và tên thì chưa lưu được');
    expect(find.text('Cần ảnh và tên dòng để lưu'), findsOneWidget);
    expect(find.textContaining('Mã sẽ là'), findsOneWidget);
    expect(find.byKey(const Key('place-later')), findsNothing, reason: 'chưa có không gian nào');

    await tester.tap(find.byKey(const Key('photo-gallery')));
    await tester.pumpAndSettle();
    expect(find.text('Cần tên dòng để lưu'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cultivar-field')), 'Anthurium clarinervium');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save-hint')), findsNothing);

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu Anthurium clarinervium'), findsOneWidget);
    expect(find.text('KL-0001'), findsOneWidget);
    expect(find.text('Chưa đặt chỗ · đặt trong Không gian sau'), findsOneWidget);
    await tester.tap(find.byKey(const Key('saved-done')));
    await tester.pumpAndSettle();

    await openCollection(tester);
    expect(find.text('Anthurium clarinervium'), findsOneWidget);
    expect(find.text('1 cây đang nuôi'), findsOneWidget);
  });

  testWidgets('ô tên dòng tắt tự sửa chính tả (tên Latin bị iOS đổi sai)',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(const Key('cultivar-field')));
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.smartQuotesType, SmartQuotesType.disabled);
  });

  testWidgets('gợi ý tên dòng đã dùng khi gõ', (tester) async {
    await seed([('KL-0001', 'Anthurium clarinervium')]);
    await launch(tester);
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('cultivar-field')), 'anth');
    await tester.pumpAndSettle();
    expect(find.text('Đang có 1 cây'), findsOneWidget);
    await tester.tap(find.text('Anthurium clarinervium').last);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(const Key('cultivar-field')));
    expect(field.controller!.text, 'Anthurium clarinervium');
  });

  testWidgets('tìm kiếm lọc lưới theo tên, không phân biệt dấu', (tester) async {
    await seed([
      ('KL-0001', 'Anthurium clarinervium'),
      ('KL-0002', 'Monstera Thái'),
      ('KL-0003', 'Philodendron gloriosum'),
    ]);
    await launch(tester);
    await openCollection(tester);
    expect(find.text('3 cây đang nuôi'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('collection-search')), 'thai');
    await tester.pumpAndSettle();
    expect(find.text('Monstera Thái'), findsOneWidget);
    expect(find.text('Anthurium clarinervium'), findsNothing);

    await tester.enterText(find.byKey(const Key('collection-search')), 'xyz');
    await tester.pumpAndSettle();
    expect(find.textContaining('Không tìm thấy cây khớp'), findsOneWidget);
  });

  testWidgets('hồ sơ cây: tên dòng, ngày mua, mã ID trong 2 chạm; đánh dấu đã chết',
      (tester) async {
    await seed([('KL-0007', 'Anthurium clarinervium')]);
    await launch(tester);
    await openCollection(tester);

    await tester.tap(find.text('Anthurium clarinervium'));
    await tester.pumpAndSettle();
    expect(find.textContaining('KL-0007 · Mua 03/2026'), findsOneWidget);
    expect(find.text('12/03/2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('plant-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đánh dấu đã chết'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plant-status')), findsOneWidget);
    expect(find.text('Đánh dấu đang nuôi'), findsOneWidget);
    expect(find.byKey(const Key('fertilize-status')), findsNothing, reason: 'cây đã chết không nhận việc');
    // pageBack() tìm tooltip tiếng Anh "Back"; ứng dụng dùng tiếng Việt.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Anthurium clarinervium'), findsNothing,
        reason: 'mặc định chỉ hiện cây đang nuôi');
    // Hàng chip cuộn ngang; trên màn hẹp chip cuối nằm ngoài khung nhìn.
    await tester.ensureVisible(find.text('Không còn nuôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Không còn nuôi'));
    await tester.pumpAndSettle();
    expect(find.text('Anthurium clarinervium'), findsOneWidget);
    expect(find.text('Đã chết'), findsOneWidget);
  });

  testWidgets('sửa tên dòng từ hồ sơ cây', (tester) async {
    await seed([('KL-0001', 'Anthurium')]);
    await launch(tester);
    await openCollection(tester);
    await tester.tap(find.text('Anthurium'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sửa hồ sơ'));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Sửa cây'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cultivar-field')), 'Anthurium warocqueanum');
    expect(find.text('Mã KL-0001 · không đổi khi sửa'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu thay đổi'));
    await tester.pumpAndSettle();

    expect(find.textContaining('KL-0001 ·'), findsOneWidget);
    expect(find.text('Anthurium warocqueanum'), findsOneWidget);
  });

  testWidgets('thêm cây vào vùng đã chọn, rồi "Thêm cây khác" giữ ngày và chỗ', (tester) async {
    await repos.spaces.save(const Space(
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
    ));
    await launch(tester);
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();

    expect(find.text('Ban công · Hứng mưa'), findsOneWidget, reason: 'phần còn lại của không gian');
    await tester.tap(find.byKey(const Key('photo-gallery')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cultivar-field')), 'Monstera');
    await tester.tap(find.byKey(const Key('date-yesterday')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('place-s1-z1')));
    await tester.tap(find.byKey(const Key('place-s1-z1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();

    expect(find.text('Đặt ở Ban công · Mái che'), findsOneWidget);
    final saved = (await repos.plants.watchAll().first).single;
    expect((saved.placement as OnMap).spaceId, 's1');

    await tester.tap(find.byKey(const Key('saved-another')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-gallery')), findsOneWidget, reason: 'ảnh đã xoá');
    final field = tester.widget<TextField>(find.byKey(const Key('cultivar-field')));
    expect(field.controller!.text, '');
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('date-yesterday'))).selected, isTrue);
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('place-s1-z1'))).selected, isTrue);
    await tester.scrollUntilVisible(find.byKey(const Key('next-code')), 200,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    expect(find.textContaining('KL-0002'), findsOneWidget);

    // Xem hồ sơ cây vừa lưu thay cho biểu mẫu.
    await tester.tap(find.byKey(const Key('photo-gallery')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cultivar-field')), 'Alocasia');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saved-view')));
    await tester.pumpAndSettle();
    expect(find.text('Alocasia'), findsOneWidget);
    expect(find.textContaining('KL-0002 ·'), findsOneWidget);
  });
}
