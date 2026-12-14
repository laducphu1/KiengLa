import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/presentation/session/session_cubit.dart';
import 'package:kieng_la/presentation/shell/nav_cubit.dart';

void main() {
  group('NavCubit', () {
    test('mở vào Hôm nay', () => expect(NavCubit().state, AppTab.today));

    blocTest<NavCubit, AppTab>(
      'chuyển tab',
      build: NavCubit.new,
      act: (c) => c
        ..select(AppTab.spaces)
        ..select(AppTab.settings),
      expect: () => [AppTab.spaces, AppTab.settings],
    );
  });

  group('SessionCubit', () {
    blocTest<SessionCubit, SessionState>(
      'đăng nhập ẩn danh xong thì sẵn sàng',
      build: () => SessionCubit(InMemoryBackend()),
      act: (c) => c.start(),
      expect: () => [
        const SessionLoading(),
        isA<SessionReady>()
            .having((s) => s.isAnonymous, 'isAnonymous', true)
            .having((s) => s.userId, 'userId', startsWith('local-')),
      ],
    );

    final failingAuth = FakeAuthRepository(failWith: Exception('offline'), signedIn: false);
    blocTest<SessionCubit, SessionState>(
      'chưa có phiên thì chờ đăng nhập; Bỏ qua khi mất mạng thì báo lỗi, thử lại khi có mạng thì sẵn sàng',
      build: () => SessionCubit(InMemoryBackend(auth: failingAuth)),
      act: (c) async {
        await c.start();
        await c.skip();
        failingAuth.failWith = null;
        await c.skip();
      },
      expect: () => [
        const SessionLoading(),
        const SessionSignedOut(),
        const SessionLoading(),
        isA<SessionError>(),
        const SessionLoading(),
        isA<SessionReady>().having((s) => s.isAnonymous, 'isAnonymous', true),
      ],
    );
  });
}
