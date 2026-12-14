import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/presentation/session/splash_loading.dart';

void main() {
  testWidgets(
    'chỉ hiện lá lúc đầu, quá 1 giây mới hiện tên app và tiến trình',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashLoading()));

      expect(find.bySemanticsLabel('Kiểng lá'), findsOneWidget);
      expect(find.byKey(const Key('splash-slow')), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      await tester.pump(const Duration(milliseconds: 999));
      expect(find.byKey(const Key('splash-slow')), findsNothing);

      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kiểng lá'), findsOneWidget);
      expect(find.text('Đang mở vườn của bạn…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('rời màn chờ trước 1 giây thì không để lại hẹn giờ', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashLoading()));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
