import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/app/app.dart';
import 'package:kieng_la/app/env.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/presentation/auth/login_page.dart';

Finder _appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

void main() {
  const onboarded = UserSettings(onboardingDone: true);

  // Đưa phần tử ra giữa màn: hàng cuối danh sách nằm dưới thanh điều hướng thì chạm trượt.
  Future<void> reveal(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<FakeAuthRepository> launch(WidgetTester tester, {FakeAuthRepository? auth, InMemoryBackend? backend}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final a = auth ?? FakeAuthRepository(signedIn: false);
    await tester.pumpWidget(KiengLaApp(
      env: AppEnv.dev,
      backend: backend ?? InMemoryBackend(auth: a, initialSettings: onboarded),
    ));
    await tester.pumpAndSettle();
    return a;
  }

  testWidgets('lần mở đầu thấy màn đăng nhập; Bỏ qua thì vào bằng tài khoản ẩn danh', (tester) async {
    final auth = await launch(tester);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
    expect(find.text('Dùng số điện thoại'), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-skip')));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
    expect(auth.isAnonymous, isTrue);
  });

  testWidgets('tạo tài khoản email, đăng xuất, rồi đăng nhập lại; sai mật khẩu thì báo', (tester) async {
    final auth = await launch(tester);
    await tester.enterText(find.byKey(const Key('login-email')), 'phu@example.com');
    await tester.enterText(find.byKey(const Key('login-password')), 'kiengla1');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login-email-create')));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
    expect(auth.accountLabel, 'phu@example.com');

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('phu@example.com'), findsOneWidget);
    await reveal(tester, find.byKey(const Key('settings-sign-out')));
    await tester.tap(find.byKey(const Key('settings-sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign-out-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login-email')), 'phu@example.com');
    await tester.enterText(find.byKey(const Key('login-password')), 'sai-mat-khau');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login-email-sign-in')));
    await tester.pumpAndSettle();
    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login-password')), 'kiengla1');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login-email-sign-in')));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
  });

  testWidgets('đăng nhập bằng số điện thoại: số bắt đầu bằng 0 đổi sang +84; sai mã thì báo', (tester) async {
    final auth = await launch(tester);
    await tester.tap(find.byKey(const Key('login-phone')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('phone-number')), '0912 345 678');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-send')));
    await tester.pumpAndSettle();
    expect(find.text('Đã gửi mã 6 số tới +84912345678.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('phone-code')), '000000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Mã xác nhận không đúng.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('phone-code')), FakeAuthRepository.phoneCode);
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-confirm')));
    await tester.pumpAndSettle();
    expect(_appBarTitle('Hôm nay'), findsOneWidget);
    expect(auth.accountLabel, '+84912345678');
  });

  testWidgets('đang ẩn danh, đăng nhập Google từ Cài đặt: giữ nguyên cây đã có', (tester) async {
    final auth = FakeAuthRepository();
    final backend = InMemoryBackend(auth: auth, initialSettings: onboarded);
    final uid = await auth.ensureSignedIn();
    await backend.repositoriesFor(uid).plants.save(Plant(
          id: 'p',
          code: 'KL-0001',
          cultivarName: 'Monstera',
          purchaseDate: DateTime(2026, 1, 1),
        ));
    await launch(tester, auth: auth, backend: backend);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const Key('settings-sign-in')));
    await tester.tap(find.byKey(const Key('settings-sign-in')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-skip')), findsNothing, reason: 'mở từ Cài đặt thì không có Bỏ qua');
    await tester.tap(find.byKey(const Key('login-google')));
    await tester.pumpAndSettle();

    expect(auth.currentUserId, uid, reason: 'nối vào tài khoản ẩn danh, không đổi ID');
    expect(find.text('ban@gmail.com'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Monstera'), findsOneWidget);
  });

  test('chuẩn hoá số điện thoại Việt Nam', () {
    expect(normalizePhone('0912 345 678'), '+84912345678');
    expect(normalizePhone('84912345678'), '+84912345678');
    expect(normalizePhone('+1 650-555-1234'), '+16505551234');
    expect(normalizePhone('  '), isNull);
  });
}
