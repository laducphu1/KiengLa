import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/settings.dart';

Finder _appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

/// Bỏ qua màn thiết lập lần đầu để test đi thẳng vào các tab.
const onboarded = UserSettings(onboardingDone: true);

void main() {
  testWidgets('mở vào Hôm nay, chuyển được giữa 4 tab', (tester) async {
    await tester.pumpWidget(
        KiengLaApp(env: AppEnv.dev, backend: InMemoryBackend(initialSettings: onboarded)));
    await tester.pumpAndSettle();

    expect(_appBarTitle('Hôm nay'), findsOneWidget);

    for (final (icon, title) in [
      (Icons.grid_view_outlined, 'Bộ sưu tập'),
      (Icons.map_outlined, 'Không gian'),
      (Icons.settings_outlined, 'Cài đặt'),
      (Icons.wb_sunny_outlined, 'Hôm nay'),
    ]) {
      await tester.tap(find.byIcon(icon));
      await tester.pumpAndSettle();
      expect(_appBarTitle(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('nút + mở màn Thêm cây và không đổi tab', (tester) async {
    await tester.pumpWidget(
        KiengLaApp(env: AppEnv.dev, backend: InMemoryBackend(initialSettings: onboarded)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Thêm cây'), findsOneWidget);

    // Màn mở dạng hộp thoại toàn màn hình nên có nút Đóng (X), không phải Quay lại.
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
  });

  testWidgets('mục chẩn đoán ghi và đếm bản ghi thử', (tester) async {
    await tester.pumpWidget(
        KiengLaApp(env: AppEnv.dev, backend: InMemoryBackend(initialSettings: onboarded)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('settings-diagnostics')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-diagnostics')));
    await tester.pumpAndSettle();

    expect(find.text('Đã có 0 bản ghi thử'), findsOneWidget);
    await tester.ensureVisible(find.text('Ghi bản ghi thử'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghi bản ghi thử'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghi bản ghi thử'));
    await tester.pumpAndSettle();
    expect(find.text('Đã có 2 bản ghi thử'), findsOneWidget);
  });

  testWidgets('lần đầu mất mạng: báo lỗi, bấm Thử lại khi có mạng thì vào được',
      (tester) async {
    final auth = FakeAuthRepository(failWith: Exception('offline'), signedIn: false);
    await tester.pumpWidget(
        KiengLaApp(env: AppEnv.dev, backend: InMemoryBackend(auth: auth, initialSettings: onboarded)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-skip')));
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsOneWidget);
    auth.failWith = null;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
  });
}
