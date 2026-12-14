import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/env.dart';
import '../../app/version.dart';
import '../../data/in_memory/in_memory_backend.dart';
import '../../data/platform/system_settings.dart';
import '../../domain/models/settings.dart';
import '../../domain/repositories/repositories.dart';
import '../auth/login_page.dart';
import '../care/care_cubit.dart';
import '../care/care_widgets.dart';
import '../care/fertilizer_types_page.dart';
import '../session/session_cubit.dart';
import 'diagnostics_page.dart';

/// S7 Cài đặt: bản tin, chăm sóc, dữ liệu, về ứng dụng (và Chẩn đoán ở bản dev).
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  late final Repositories _repos = context.read<Repositories>();
  late final Stream<UserSettings> _settings = _repos.settings.watch();
  late final Stream<int> _pendingPhotos = _repos.photos.watchPendingUploads();

  /// Quyền thông báo: null là chưa hỏi.
  bool? _granted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Quay lại từ Cài đặt điện thoại: đọc lại quyền để thẻ cảnh báo tự biến mất.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final v = await _repos.notifications.permissionGranted();
    if (mounted) setState(() => _granted = v);
  }

  @override
  Widget build(BuildContext context) {
    final env = context.read<AppEnv>();
    final care = context.watch<CareCubit>().state;
    final alive = care.plants.where((p) => p.isAlive).length;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<UserSettings>(
      stream: _settings,
      builder: (context, snap) {
        final s = snap.data;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 76,
            centerTitle: false,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cài đặt',
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (s != null)
                  Text(
                    'Bản tin ${_time(s)} · ${s.city.label} · $alive cây',
                    key: const Key('settings-summary'),
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          body: s == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (_granted == false) _NotificationsOff(time: _time(s)),
                    _digestSection(context, s),
                    _careSection(context, care, s),
                    _dataSection(context),
                    _Section(
                      title: 'Về ứng dụng',
                      children: [
                        _Row(
                          icon: Icons.info_outline,
                          title: 'Kiểng lá $appVersion',
                          subtitle: 'Lời khuyên mưa nắng hiện có cho Huế',
                        ),
                      ],
                    ),
                    if (env.isDev)
                      _Section(
                        title: 'Bản dev',
                        children: [
                          _Row(
                            key: const Key('settings-diagnostics'),
                            icon: Icons.code,
                            title: 'Chẩn đoán',
                            subtitle:
                                'Cây mẫu, thời tiết mẫu, kiểm tra đồng bộ',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const DiagnosticsPage(),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
        );
      },
    );
  }

  static String _time(UserSettings s) =>
      '${s.digestHour.toString().padLeft(2, '0')}:${s.digestMinute.toString().padLeft(2, '0')}';

  Widget _digestSection(BuildContext context, UserSettings s) {
    final care = context.read<CareCubit>();
    final o = care.state.overview;
    final due = o.dueFertilize.length;
    final advice = {for (final t in o.weatherTasks(care.now())) t.advice.title};
    final parts = [
      if (due > 0) '$due cây đến hạn bón',
      if (advice.isNotEmpty) 'lời khuyên ${advice.join(', ')}',
    ];
    final preview = parts.isEmpty
        ? 'Hôm nay chưa có việc, nên chưa có bản tin.'
        : 'Hôm nay: ${parts.join(' · ')}.';
    return _Section(
      title: 'Bản tin hằng ngày',
      footer: s.city.hasWeatherRules
          ? preview
          : 'Bón phân vẫn nhắc theo lịch. Lời khuyên mưa nắng hiện chỉ có cho Huế.',
      children: [
        _Row(
          key: const Key('settings-notifications'),
          icon: _granted == false
              ? Icons.notifications_off_outlined
              : Icons.notifications_outlined,
          title: 'Thông báo',
          subtitle: switch (_granted) {
            true => 'Đang bật',
            false => 'Đang tắt',
            null => 'Chưa bật',
          },
          trailing: _granted == null
              ? FilledButton.tonal(
                  key: const Key('enable-notifications-settings'),
                  onPressed: () async {
                    final ok = await _repos.notifications.enable();
                    if (mounted) setState(() => _granted = ok);
                  },
                  child: const Text('Bật'),
                )
              : null,
        ),
        _Row(
          key: const Key('settings-digest-time'),
          icon: Icons.schedule,
          title: 'Giờ nhận',
          subtitle: 'Chỉ gửi khi có việc',
          value: _time(s),
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(
                hour: s.digestHour,
                minute: s.digestMinute,
              ),
              helpText: 'Giờ nhận bản tin',
            );
            if (picked != null) {
              await _repos.settings.save(
                s.copyWith(
                  digestHour: picked.hour,
                  digestMinute: picked.minute,
                ),
              );
            }
          },
        ),
        _Row(
          key: const Key('settings-city'),
          icon: Icons.location_city,
          title: 'Thành phố',
          subtitle: s.city.hasWeatherRules
              ? 'Có lời khuyên mưa nắng'
              : 'Chưa có lời khuyên mưa nắng',
          value: s.city.label,
          onTap: () async {
            final picked = await _pickCity(context, s.city);
            if (picked != null && picked != s.city) {
              await _repos.settings.save(s.copyWith(city: picked));
            }
          },
        ),
      ],
    );
  }

  Widget _careSection(BuildContext context, CareState care, UserSettings s) {
    final n = care.fertilizerTypes.length;
    final last = care.overview.lastFertilizer?.name;
    return _Section(
      title: 'Chăm sóc',
      footer:
          'Chu kỳ riêng đặt ở Không gian (chạm vào vùng) hoặc Hồ sơ cây (Đổi chu kỳ).',
      children: [
        _Row(
          key: const Key('settings-fertilizers'),
          icon: Icons.eco_outlined,
          title: 'Loại phân bón',
          subtitle: n == 0
              ? 'Chưa có loại nào'
              : (last == null ? '$n loại' : '$n loại · đang dùng $last'),
          onTap: () => openFertilizerTypes(context),
        ),
        _Row(
          key: const Key('settings-default-interval'),
          icon: Icons.event_repeat,
          title: 'Chu kỳ bón mặc định',
          subtitle: 'Cho cây chưa có chu kỳ riêng',
          value: '${s.defaultFertilizeDays} ngày',
          onTap: () async {
            final choice = await showIntervalDialog(
              context,
              title: 'Chu kỳ bón phân mặc định',
              current: s.defaultFertilizeDays,
              inheritedLabel: null,
            );
            final days = choice?.days;
            if (days != null && days != s.defaultFertilizeDays) {
              await _repos.settings.save(
                s.copyWith(defaultFertilizeDays: days),
              );
            }
          },
        ),
      ],
    );
  }

  Widget _dataSection(BuildContext context) {
    final backend = context.read<Backend>();
    final sessionCubit = context.read<SessionCubit>();
    final session = context.watch<SessionCubit>().state;
    final anonymous = session is SessionReady && session.isAnonymous;
    final account = sessionCubit.auth.accountLabel;
    return StreamBuilder<int>(
      stream: _pendingPhotos,
      builder: (context, snap) {
        final pending = snap.data ?? 0;
        final where = backend is InMemoryBackend ? backend.label : 'Tự đồng bộ lên đám mây khi có mạng';
        return _Section(
          title: 'Dữ liệu',
          footer: anonymous
              ? 'Gỡ ứng dụng hoặc đổi máy là mất dữ liệu, vì tài khoản ẩn danh chỉ gắn với máy này. '
                  'Đăng nhập để giữ lại.'
              : null,
          children: [
            _Row(
              key: const Key('settings-account'),
              icon: Icons.person_outline,
              title: 'Tài khoản',
              subtitle: anonymous ? 'Ẩn danh, gắn với máy này' : (account ?? 'Đã đăng nhập'),
              trailing: anonymous
                  ? FilledButton.tonal(
                      key: const Key('settings-sign-in'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => BlocProvider.value(
                          value: sessionCubit,
                          child: const LoginPage(linking: true),
                        ),
                      )),
                      child: const Text('Đăng nhập'),
                    )
                  : null,
            ),
            _Row(
              key: const Key('settings-sync'),
              icon: Icons.cloud_done_outlined,
              title: 'Đồng bộ',
              subtitle: pending == 0 ? where : '$where · $pending ảnh đang chờ tải lên',
            ),
            if (!anonymous)
              _Row(
                key: const Key('settings-sign-out'),
                icon: Icons.logout,
                title: 'Đăng xuất',
                subtitle: 'Dữ liệu vẫn ở trên đám mây; đăng nhập lại để xem',
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Đăng xuất?'),
                      content: Text('Đăng nhập lại bằng ${account ?? 'tài khoản này'} để xem bộ sưu tập.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
                        FilledButton(
                          key: const Key('sign-out-confirm'),
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Đăng xuất'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await sessionCubit.signOut();
                },
              ),
          ],
        );
      },
    );
  }
}

/// Bảng chọn thành phố, mỗi thành phố nói rõ có lời khuyên thời tiết hay không.
Future<City?> _pickCity(
  BuildContext context,
  City current,
) => showModalBottomSheet<City>(
  context: context,
  showDragHandle: true,
  // Bốn thành phố có dòng mô tả cao hơn nửa màn hình nhỏ: cho cao hơn và cuộn được.
  isScrollControlled: true,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Thành phố',
                style: text.titleLarge?.copyWith(fontSize: 22, height: 28 / 22),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
              child: Text(
                'Dùng để lấy dự báo thời tiết cho bản tin.',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            RadioGroup<City>(
              groupValue: current,
              onChanged: (c) => Navigator.pop(context, c),
              child: Column(
                children: [
                  for (final c in City.values)
                    RadioListTile<City>(
                      key: Key('city-${c.name}'),
                      value: c,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      title: Text(c.label),
                      subtitle: Text(
                        c.hasWeatherRules
                            ? 'Có lời khuyên mưa nắng'
                            : 'Chưa có lời khuyên thời tiết; vẫn nhắc bón theo lịch',
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  },
);

/// Thông báo bị từ chối: ứng dụng không tự hỏi lại được, chỉ dẫn sang Cài đặt điện thoại.
class _NotificationsOff extends StatelessWidget {
  const _NotificationsOff({required this.time});

  final String time;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('notifications-off'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notifications_off_outlined,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Thông báo đang tắt', style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Bản tin $time sẽ không đến. Ứng dụng không tự bật lại được, '
                  'bạn bật trong Cài đặt của điện thoại.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('open-phone-settings'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    if (!await openPhoneSettings()) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Không mở được. Vào Cài đặt › Kiểng lá › Thông báo trên điện thoại.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Mở Cài đặt điện thoại'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Nhóm cài đặt: tiêu đề màu chính, các dòng trong một thẻ bo góc, chú thích dưới.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.footer});

  final String title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Text(
              title,
              style: text.titleSmall?.copyWith(color: scheme.primary),
            ),
          ),
          Material(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, c) in children.indexed) ...[
                  if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
                  c,
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                footer!,
                key: Key('footer-$title'),
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Giá trị hiện tại bên phải, ví dụ "17:00", "Huế".
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      minTileHeight: 64,
      leading: Icon(icon, color: scheme.onSurfaceVariant),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      onTap: onTap,
      trailing:
          trailing ??
          (value == null && onTap == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (value != null)
                      Text(
                        value!,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (onTap != null) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                    ],
                  ],
                )),
    );
  }
}
