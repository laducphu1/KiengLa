import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/repositories.dart';
import '../session/session_cubit.dart';

/// Màn đăng nhập: Google, email/mật khẩu.
///
/// Lần mở đầu có "Bỏ qua" để dùng ẩn danh. Mở từ Cài đặt khi đang ẩn danh
/// ([linking]) thì tạo tài khoản sẽ nối vào dữ liệu hiện có.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.linking = false});

  final bool linking;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AuthRepository auth) action) async {
    final session = context.read<SessionCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await action(session.auth);
      session.refresh();
      navigator.popUntil((r) => r.isFirst);
    } on AuthFailure catch (e) {
      if (e.code != 'cancelled') {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Không đăng nhập được: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _emailReady =>
      _email.text.trim().contains('@') && _password.text.isNotEmpty;

  Future<void> _forgot() async {
    final messenger = ScaffoldMessenger.of(context);
    final email = _email.text.trim();
    if (!email.contains('@')) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nhập email trước, rồi bấm Quên mật khẩu.'),
        ),
      );
      return;
    }
    try {
      await context.read<SessionCubit>().auth.sendPasswordReset(email);
      messenger.showSnackBar(
        SnackBar(content: Text('Đã gửi thư đặt lại mật khẩu tới $email.')),
      );
    } on AuthFailure catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(
        title: widget.linking ? const Text('Đăng nhập') : null,
        actions: [
          if (!widget.linking)
            TextButton(
              key: const Key('login-skip'),
              onPressed: _busy
                  ? null
                  : () => context.read<SessionCubit>().skip(),
              child: const Text('Bỏ qua'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (!widget.linking) ...[
              Icon(Icons.eco_outlined, size: 48, color: scheme.primary),
              const SizedBox(height: 12),
              Text(
                'Kiểng lá',
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              widget.linking
                  ? 'Tạo tài khoản để giữ bộ sưu tập khi đổi máy hoặc cài lại ứng dụng. '
                        'Cây và nhật ký đang có được giữ nguyên.'
                  : 'Đăng nhập để giữ bộ sưu tập khi đổi máy hoặc cài lại ứng dụng.',
              style: muted,
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              key: const Key('login-google'),
              onPressed: _busy ? null : () => _run((a) => a.signInWithGoogle()),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const _GoogleMark(),
              label: const Text('Tiếp tục với Google'),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('hoặc dùng email', style: muted),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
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
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('login-password'),
                    controller: _password,
                    obscureText: _hidePassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      helperText: 'Tạo tài khoản mới: ít nhất 6 ký tự',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _hidePassword
                            ? 'Hiện mật khẩu'
                            : 'Ẩn mật khẩu',
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('login-email-create'),
                    onPressed: _busy || !_emailReady
                        ? null
                        : () => _run(
                            (a) => a.createAccountWithEmail(
                              _email.text,
                              _password.text,
                            ),
                          ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Tạo tài khoản'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('login-email-sign-in'),
                    onPressed: _busy || !_emailReady
                        ? null
                        : () => _run(
                            (a) =>
                                a.signInWithEmail(_email.text, _password.text),
                          ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Đăng nhập'),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('login-forgot'),
                onPressed: _busy ? null : _forgot,
                child: const Text('Quên mật khẩu?'),
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 8),
              const Center(child: CircularProgressIndicator()),
            ],
            const SizedBox(height: 16),
            Text(
              widget.linking
                  ? 'Đăng nhập vào tài khoản đã có từ trước thì dữ liệu trên máy này không gộp vào tài khoản đó.'
                  : 'Bỏ qua thì dữ liệu chỉ gắn với máy này. Có thể đăng nhập sau trong Cài đặt.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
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
