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
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<FakeAuthRepository> launch(
    WidgetTester tester, {
    FakeAuthRepository? auth,
    InMemoryBackend? backend,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final a = auth ?? FakeAuthRepository(signedIn: false);
    await tester.pumpWidget(
      KiengLaApp(
        env: AppEnv.dev,
        backend:
            backend ?? InMemoryBackend(auth: a, initialSettings: onboarded),
      ),
    );
    await tester.pumpAndSettle();
    return a;
  }

  testWidgets(
    'lần mở đầu thấy màn đăng nhập; Bỏ qua thì vào bằng tài khoản ẩn danh',
    (tester) async {
      final auth = await launch(tester);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Dùng số điện thoại'), findsNothing);

      await tester.tap(find.byKey(const Key('login-skip')));
      await tester.pumpAndSettle();
      expect(_appBarTitle('Hôm nay'), findsOneWidget);
      expect(auth.isAnonymous, isTrue);
    },
  );

  testWidgets(
    'tạo tài khoản email, đăng xuất, rồi đăng nhập lại; sai mật khẩu thì báo',
    (tester) async {
      final auth = await launch(tester);
      await tester.tap(find.byKey(const Key('login-email-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login-mode-create')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login-email')),
        'phu@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password')),
        'kiengla1',
      );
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

      await tester.tap(find.byKey(const Key('login-email-start')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login-email')),
        'phu@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password')),
        'sai-mat-khau',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('login-email-sign-in')));
      await tester.pumpAndSettle();
      expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login-password')),
        'kiengla1',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('login-email-sign-in')));
      await tester.pumpAndSettle();
      expect(_appBarTitle('Hôm nay'), findsOneWidget);
    },
  );

  testWidgets(
    'đang ẩn danh, đăng nhập Google từ Cài đặt: giữ nguyên cây đã có',
    (tester) async {
      final auth = FakeAuthRepository();
      final backend = InMemoryBackend(auth: auth, initialSettings: onboarded);
      final uid = await auth.ensureSignedIn();
      await backend
          .repositoriesFor(uid)
          .plants
          .save(
            Plant(
              id: 'p',
              code: 'KL-0001',
              cultivarName: 'Monstera',
              purchaseDate: DateTime(2026, 1, 1),
            ),
          );
      await launch(tester, auth: auth, backend: backend);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const Key('settings-sign-in')));
      await tester.tap(find.byKey(const Key('settings-sign-in')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('login-skip')),
        findsNothing,
        reason: 'mở từ Cài đặt thì không có Bỏ qua',
      );
      await tester.tap(find.byKey(const Key('login-google')));
      await tester.pumpAndSettle();

      expect(
        auth.currentUserId,
        uid,
        reason: 'nối vào tài khoản ẩn danh, không đổi ID',
      );
      expect(find.text('ban@gmail.com'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.grid_view_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Monstera'), findsOneWidget);
    },
  );

  testWidgets(
    'email: nút khoá nói còn thiếu gì; quên mật khẩu báo đã gửi; quay lại Google',
    (tester) async {
      await launch(tester);
      expect(
        find.byKey(const Key('login-email')),
        findsNothing,
        reason: 'email chỉ mở khi chọn',
      );
      await tester.tap(find.byKey(const Key('login-email-start')));
      await tester.pumpAndSettle();

      Finder blocked(String text) => find.byWidgetPredicate(
        (w) =>
            w is Text && w.key == const Key('login-blocked') && w.data == text,
      );
      expect(blocked('Nhập email để đăng nhập.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login-mode-create')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login-email')),
        'phu@example.com',
      );
      await tester.enterText(find.byKey(const Key('login-password')), 'abcd');
      await tester.pump();
      expect(find.text('Ít nhất 6 ký tự · còn thiếu 2'), findsOneWidget);
      expect(
        blocked('Nhập thêm 2 ký tự mật khẩu để tạo tài khoản.'),
        findsOneWidget,
      );
      final create = tester.widget<FilledButton>(
        find.byKey(const Key('login-email-create')),
      );
      expect(create.onPressed, isNull);

      await tester.enterText(find.byKey(const Key('login-password')), 'abcdef');
      await tester.pump();
      expect(find.byKey(const Key('login-blocked')), findsNothing);

      await tester.tap(find.byKey(const Key('login-mode-sign-in')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login-forgot')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-reset-sent')), findsOneWidget);
      expect(find.textContaining('Tới phu@example.com.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login-other')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-google')), findsOneWidget);
      expect(find.byKey(const Key('login-email')), findsNothing);
    },
  );
}
