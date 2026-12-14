import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/photos/photo_processing.dart';

import '../domain/repositories/repositories.dart';
import '../domain/models/settings.dart';
import '../presentation/auth/login_page.dart';
import '../presentation/care/care_widgets.dart';
import '../presentation/onboarding/onboarding_page.dart';
import '../presentation/session/session_cubit.dart';
import '../presentation/shell/app_shell.dart';
import '../presentation/shell/nav_cubit.dart';
import 'env.dart';

class KiengLaApp extends StatelessWidget {
  KiengLaApp({
    super.key,
    required this.env,
    required this.backend,
    PhotoPicker? photoPicker,
    this.photoProcessor = const ImagePhotoProcessor(),
    this.clock,
  }) : photoPicker = photoPicker ?? ImagePickerPhotoPicker();

  final AppEnv env;
  final Backend backend;

  /// Thay bằng bản giả trong test.
  final PhotoPicker photoPicker;
  final PhotoProcessor photoProcessor;

  /// Đồng hồ cho việc đến hạn; test truyền ngày cố định.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: env),
          RepositoryProvider.value(value: backend),
          RepositoryProvider.value(value: photoPicker),
          RepositoryProvider.value(value: photoProcessor),
        ],
        child: BlocProvider(
          create: (_) => SessionCubit(backend)..start(),
          child: MaterialApp(
            title: 'Kiểng lá',
            locale: const Locale('vi'),
            supportedLocales: const [Locale('vi'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              colorSchemeSeed: const Color(0xFF2E7D32),
              useMaterial3: true,
            ),
            // Cung cấp kho dữ liệu PHÍA TRÊN Navigator để mọi trang mở bằng
            // Navigator.push (Thêm cây, Hồ sơ cây...) đều đọc được.
            builder: (context, child) =>
                BlocBuilder<SessionCubit, SessionState>(
              buildWhen: (a, b) => a.runtimeType != b.runtimeType || a != b,
              builder: (context, state) => state is SessionReady
                  ? RepositoryProvider<Repositories>.value(
                      value: state.repositories,
                      child: CareScope(
                        key: ValueKey(state.repositories),
                        repositories: state.repositories,
                        clock: clock,
                        child: child!,
                      ),
                    )
                  : child!,
            ),
            home: const SessionGate(),
          ),
        ),
      );
}

/// Chờ đăng nhập xong mới mở các tab; mỗi tab đọc kho dữ liệu của người dùng.
class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SessionCubit, SessionState>(
        builder: (context, state) => switch (state) {
          SessionLoading() =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          SessionSignedOut() => const LoginPage(),
          SessionError(:final message) => Scaffold(
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.read<SessionCubit>().skip(),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SessionReady() => const _OnboardingGate(),
        },
      );
}

/// Người dùng chưa qua màn thiết lập lần đầu (S6) thì thấy nó trước.
class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate();

  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  late final Stream<UserSettings> _settings =
      context.read<Repositories>().settings.watch();

  @override
  Widget build(BuildContext context) => StreamBuilder<UserSettings>(
        stream: _settings,
        builder: (context, snap) {
          final settings = snap.data;
          if (settings == null) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (!settings.onboardingDone) return OnboardingPage(initial: settings);
          return BlocProvider(create: (_) => NavCubit(), child: const _DigestOpenListener(child: AppShell()));
        },
      );
}

/// Chạm vào thông báo bản tin thì mở S1 Hôm nay (FR4.5), dù đang ở trang nào.
class _DigestOpenListener extends StatefulWidget {
  const _DigestOpenListener({required this.child});

  final Widget child;

  @override
  State<_DigestOpenListener> createState() => _DigestOpenListenerState();
}

class _DigestOpenListenerState extends State<_DigestOpenListener> {
  late final StreamSubscription<void> _sub =
      context.read<Repositories>().notifications.digestOpened.listen((_) {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    context.read<NavCubit>().select(AppTab.today);
  });

  @override
  void initState() {
    super.initState();
    _sub; // đăng ký ngay khi vào
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
