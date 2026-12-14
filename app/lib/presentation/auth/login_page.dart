import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/repositories.dart';
import '../session/session_cubit.dart';
import '../session/splash_loading.dart';

/// Màn đăng nhập: Google, email/mật khẩu.
///
/// Lần mở đầu: nửa trên nền xanh rừng với lá của logo, nối liền từ splash, và
/// "Bỏ qua" để dùng ẩn danh. Mở từ Cài đặt khi đang ẩn danh ([linking]) thì là
/// trang thường có nút quay lại; tạo tài khoản sẽ nối vào dữ liệu hiện có.
///
/// Email mở ra khi cần, với một nút chuyển Đăng nhập / Tạo tài khoản. Lỗi báo
/// ngay dưới ô nhập; nút bị khoá thì có dòng nói còn thiếu gì.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.linking = false});

  final bool linking;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

enum _Mode { signIn, create }

const _minPassword = 6;

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;

  /// Đang ở bước nhập email (false: chỉ có hai lựa chọn Google / email).
  bool _emailOpen = false;
  late _Mode _mode = widget.linking ? _Mode.create : _Mode.signIn;

  String? _emailError;
  String? _passwordError;

  /// Đã gửi thư đặt lại mật khẩu tới địa chỉ này.
  String? _resetSentTo;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function(AuthRepository auth) action, {
    bool inline = false,
  }) async {
    final session = context.read<SessionCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _emailError = null;
      _passwordError = null;
    });
    try {
      await action(session.auth);
      session.refresh();
      navigator.popUntil((r) => r.isFirst);
    } on AuthFailure catch (e) {
      if (e.code == 'cancelled') return;
      if (!inline) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      } else if (e.code == 'invalid-email' ||
          e.code == 'email-already-in-use') {
        setState(() => _emailError = e.message);
      } else {
        setState(() => _passwordError = e.message);
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Không đăng nhập được: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _emailOk => _email.text.trim().contains('@');
  int get _missing =>
      (_minPassword - _password.text.length).clamp(0, _minPassword);

  /// Vì sao nút chính đang khoá; null là bấm được.
  String? get _blockedReason {
    final doing = _mode == _Mode.signIn ? 'đăng nhập' : 'tạo tài khoản';
    if (!_emailOk) return 'Nhập email để $doing.';
    if (_password.text.isEmpty) return 'Nhập mật khẩu để $doing.';
    if (_mode == _Mode.create && _missing > 0) {
      return 'Nhập thêm $_missing ký tự mật khẩu để tạo tài khoản.';
    }
    return null;
  }

  void _submit() => _run(
    (a) => _mode == _Mode.signIn
        ? a.signInWithEmail(_email.text.trim(), _password.text)
        : a.createAccountWithEmail(_email.text.trim(), _password.text),
    inline: true,
  );

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _emailError = 'Nhập email trước, rồi bấm Quên mật khẩu.');
      return;
    }
    try {
      await context.read<SessionCubit>().auth.sendPasswordReset(email);
      setState(() {
        _resetSentTo = email;
        _emailError = null;
        _passwordError = null;
        _password.clear();
      });
    } on AuthFailure catch (e) {
      setState(() => _emailError = e.message);
    }
  }

  void _changed() => setState(() {
    _emailError = null;
    _passwordError = null;
  });

  @override
  Widget build(BuildContext context) {
    final content = _emailOpen ? _emailStep(context) : _options(context);
    if (widget.linking) {
      return Scaffold(
        appBar: AppBar(title: const Text('Giữ dữ liệu bằng tài khoản')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const _KeepDataCard(),
              const SizedBox(height: 24),
              ...content,
            ],
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        // Nền sáng để khi bàn phím mở, phần dưới tấm nội dung không lộ màu
        // xanh rừng; màu xanh chỉ nằm ở đầu trang và sau hai góc bo.
        backgroundColor: scheme.surface,
        body: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              _BrandHeader(
                compact: _emailOpen,
                height: _emailOpen
                    ? 236
                    : (box.maxHeight * 0.55).clamp(300.0, 520.0),
                onSkip: _busy
                    ? null
                    : () => context.read<SessionCubit>().skip(),
              ),
              Expanded(
                child: ColoredBox(
                  color: splashBackground,
                  child: Material(
                    color: scheme.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SafeArea(
                      top: false,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        children: content,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _options(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return [
      FilledButton.tonalIcon(
        key: const Key('login-google'),
        onPressed: _busy ? null : () => _run((a) => a.signInWithGoogle()),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const _GoogleMark(),
        label: const Text('Tiếp tục với Google'),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('login-email-start'),
        onPressed: _busy ? null : () => setState(() => _emailOpen = true),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const Icon(Icons.mail_outline),
        label: const Text('Tiếp tục với email'),
      ),
      if (_busy) ...[
        const SizedBox(height: 16),
        const Center(child: CircularProgressIndicator()),
      ],
      const SizedBox(height: 24),
      Text(
        widget.linking
            ? 'Đăng nhập vào tài khoản đã có từ trước thì dữ liệu trên máy này không gộp vào tài khoản đó.'
            : 'Bỏ qua thì dữ liệu chỉ gắn với máy này. Có thể đăng nhập sau trong Cài đặt.',
        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
    ];
  }

  List<Widget> _emailStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final blocked = _blockedReason;
    final signIn = _mode == _Mode.signIn;
    String? helper;
    if (!signIn) {
      helper = _missing > 0
          ? 'Ít nhất $_minPassword ký tự · còn thiếu $_missing'
          : 'Ít nhất $_minPassword ký tự';
    }
    return [
      SegmentedButton<_Mode>(
        segments: const [
          ButtonSegment(
            value: _Mode.signIn,
            label: Text('Đăng nhập', key: Key('login-mode-sign-in')),
          ),
          ButtonSegment(
            value: _Mode.create,
            label: Text('Tạo tài khoản', key: Key('login-mode-create')),
          ),
        ],
        selected: {_mode},
        onSelectionChanged: _busy
            ? null
            : (s) => setState(() {
                _mode = s.first;
                _emailError = null;
                _passwordError = null;
                _resetSentTo = null;
              }),
      ),
      const SizedBox(height: 20),
      AutofillGroup(
        child: Column(
          children: [
            TextField(
              key: const Key('login-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Email',
                border: const OutlineInputBorder(),
                errorText: _emailError,
              ),
              onChanged: (_) => _changed(),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('login-password'),
              controller: _password,
              obscureText: _hidePassword,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: [
                signIn ? AutofillHints.password : AutofillHints.newPassword,
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (!_busy && blocked == null) _submit();
              },
              decoration: InputDecoration(
                labelText: 'Mật khẩu',
                border: const OutlineInputBorder(),
                helperText: helper,
                errorText: _passwordError,
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              onChanged: (_) => _changed(),
            ),
          ],
        ),
      ),
      if (_resetSentTo case final sentTo?) ...[
        const SizedBox(height: 16),
        _ResetSentCard(email: sentTo),
      ],
      const SizedBox(height: 16),
      FilledButton(
        key: Key(signIn ? 'login-email-sign-in' : 'login-email-create'),
        onPressed: _busy || blocked != null ? null : _submit,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: _busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(signIn ? 'Đăng nhập' : 'Tạo tài khoản'),
      ),
      if (blocked != null) ...[
        const SizedBox(height: 8),
        Text(
          blocked,
          key: const Key('login-blocked'),
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
      if (signIn)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('login-forgot'),
            onPressed: _busy ? null : _forgot,
            child: const Text('Quên mật khẩu?'),
          ),
        ),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          key: const Key('login-other'),
          onPressed: _busy
              ? null
              : () => setState(() {
                  _emailOpen = false;
                  _emailError = null;
                  _passwordError = null;
                  _resetSentTo = null;
                }),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Cách khác: Google'),
        ),
      ),
    ];
  }
}

/// Nửa trên nền xanh rừng: lá của logo, tên app, "Bỏ qua".
class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.compact,
    required this.height,
    required this.onSkip,
  });

  final bool compact;
  final double height;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFF3EFD9);
    final text = Theme.of(context).textTheme;
    final leaf = compact ? 56.0 : 104.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      height: height,
      color: splashBackground,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: leaf,
                      height: leaf,
                      child: Image.asset(
                        'assets/splash/leaf.png',
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kiểng lá',
                      style: (compact ? text.titleLarge : text.headlineMedium)
                          ?.copyWith(color: cream, fontWeight: FontWeight.w600),
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Đăng nhập để giữ bộ sưu tập khi đổi máy hoặc cài lại ứng dụng.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xFFC9D6C2),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 8,
              child: TextButton(
                key: const Key('login-skip'),
                onPressed: onSkip,
                style: TextButton.styleFrom(foregroundColor: cream),
                child: const Text('Bỏ qua'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mở từ Cài đặt: nói rõ dữ liệu đang có được giữ.
class _KeepDataCard extends StatelessWidget {
  const _KeepDataCard();

  @override
  Widget build(BuildContext context) => _InfoCard(
    icon: Icons.cloud_done_outlined,
    title: 'Cây và nhật ký trên máy này được giữ nguyên',
    body:
        'Tạo tài khoản mới thì mọi thứ đang có chuyển sang tài khoản đó, dùng được khi đổi máy.',
  );
}

class _ResetSentCard extends StatelessWidget {
  const _ResetSentCard({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) => _InfoCard(
    key: const Key('login-reset-sent'),
    icon: Icons.mark_email_read_outlined,
    title: 'Đã gửi thư đặt lại mật khẩu',
    body: 'Tới $email. Mở thư, đặt mật khẩu mới rồi đăng nhập lại ở đây.',
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chữ G đơn giản cho nút Google (không dùng logo có bản quyền).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => const Text(
    'G',
    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    semanticsLabel: '',
  );
}
