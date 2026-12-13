import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/care_overview.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/models/weather.dart';
import '../../domain/repositories/repositories.dart';
import '../care/care_cubit.dart';
import '../care/care_widgets.dart';
import '../spaces/space_dialogs.dart';

String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _mm(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String _lowerFirst(String s) => s.isEmpty ? s : '${s[0].toLowerCase()}${s.substring(1)}';

IconData _iconFor(ActiveAdvice? a) => switch (a?.ruleId) {
      'heat_dry' => Icons.wb_sunny_outlined,
      null => Icons.wb_cloudy_outlined,
      _ => Icons.thunderstorm_outlined,
    };

/// Chấm màu loại vùng, đặt trước tên chỗ (thiết kế Hôm nay).
class ZoneDot extends StatelessWidget {
  const ZoneDot(this.condition, {super.key});

  final ZoneCondition condition;

  @override
  Widget build(BuildContext context) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: conditionColor(condition), shape: BoxShape.circle),
      );
}

/// Thẻ thời tiết 24 giờ tới. Có việc theo thời tiết thì nền xanh nước để nổi
/// bật; giữa đợt hoặc bình thường thì nền trung tính; thiếu dữ liệu thì báo rõ (FR4.6).
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key, required this.state, required this.now});

  final CareState state;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final w = state.weather;
    const margin = EdgeInsets.fromLTRB(16, 8, 16, 0);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    if (!state.city.hasWeatherRules) {
      return Card.filled(
        margin: margin,
        shape: shape,
        color: scheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Chưa có lời khuyên thời tiết cho ${state.city.label}. Việc theo lịch vẫn nhắc bình thường.',
              style: text.bodyMedium),
        ),
      );
    }

    if (w == null || !w.isUsableAt(now)) {
      return Card.outlined(
        key: const Key('weather-missing'),
        margin: margin,
        shape: shape.copyWith(side: BorderSide(color: scheme.outline)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.cloud_off_outlined, size: 32, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Chưa có dữ liệu thời tiết', style: text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  w == null
                      ? 'Việc theo lịch vẫn hiện bình thường bên dưới; tự kiểm tra trời trước khi bón.'
                      : 'Dự báo cập nhật lần cuối lúc ${_hm(w.fetchedAt)} ngày ${w.fetchedAt.day}/${w.fetchedAt.month}. '
                          'Việc theo lịch vẫn hiện bình thường bên dưới; tự kiểm tra trời trước khi bón.',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ]),
            ),
          ]),
        ),
      );
    }

    final s = w.summary!;
    final reminded = [for (final a in w.active) if (a.remind) a];
    final quiet = [for (final a in w.active) if (!a.remind) a];
    final tinted = reminded.isNotEmpty;
    final fg = tinted ? scheme.onTertiaryContainer : scheme.onSurface;
    final title = tinted
        ? reminded.map((a) => a.title).join(' · ')
        : quiet.isNotEmpty
            ? 'Đang trong đợt ${_lowerFirst(quiet.first.title)}'
            : 'Thời tiết bình thường';

    return Card.filled(
      key: const Key('weather-summary'),
      margin: margin,
      shape: shape,
      color: tinted ? scheme.tertiaryContainer : scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: fg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(_iconFor(reminded.firstOrNull ?? quiet.firstOrNull), size: 32, color: fg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: text.titleMedium?.copyWith(color: fg)),
                  const SizedBox(height: 2),
                  for (final a in reminded) Text(a.reason, style: text.bodyMedium?.copyWith(color: fg)),
                  // Đang trong đợt nhưng hôm nay không nhắc (quy tắc v2): cho biết, không tạo việc.
                  for (final a in quiet)
                    Text(
                      tinted
                          ? '${a.title}: ${_lowerFirst(a.reason)}. Hôm nay không có việc thêm.'
                          : '${a.reason}. Hôm nay không có việc thêm.',
                      key: Key('weather-ongoing-${a.ruleId}'),
                      style: text.bodyMedium?.copyWith(color: fg),
                    ),
                  if (w.active.isEmpty)
                    Text('Không có việc thêm vì thời tiết.', style: text.bodyMedium?.copyWith(color: fg)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _Stat(label: 'Mưa', value: '${_mm(s.next24hRainMm)} mm'),
              const SizedBox(width: 8),
              _Stat(label: 'Cao nhất', value: '${_mm(s.next24hTempMaxC)}°C'),
              const SizedBox(width: 8),
              _Stat(label: 'Độ ẩm thấp', value: '${s.next24hHumidityMinPct}%'),
            ]),
            const SizedBox(height: 12),
            Text('${state.city.label} · cập nhật ${_hm(w.fetchedAt)}',
                style: text.labelSmall?.copyWith(color: tinted ? fg : scheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
          Text(value, style: text.titleMedium?.copyWith(color: scheme.onSurface)),
        ]),
      ),
    );
  }
}

/// Tiêu đề một mục trên Hôm nay, kèm số đếm nhỏ bên phải.
class TodaySectionHeader extends StatelessWidget {
  const TodaySectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(title, style: text.titleMedium),
        const SizedBox(width: 12),
        if (trailing != null)
          Expanded(
            child: Text(trailing!,
                textAlign: TextAlign.end,
                style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
      ]),
    );
  }
}

/// Việc theo thời tiết: mỗi quy tắc một thẻ, mỗi chỗ một dòng xác nhận bằng một
/// chạm (FR4.5). Tên và lý do quy tắc đã ở thẻ thời tiết; chỉ nhắc lại khi có
/// từ hai quy tắc.
class WeatherTasksSection extends StatelessWidget {
  const WeatherTasksSection({super.key, required this.tasks});

  final List<WeatherTask> tasks;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final byRule = <String, List<WeatherTask>>{};
    for (final t in tasks) {
      (byRule[t.advice.ruleId] ??= []).add(t);
    }
    final done = tasks.where((t) => t.done).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodaySectionHeader('Theo thời tiết', trailing: '$done/${tasks.length} chỗ xong'),
        for (final group in byRule.values)
          Card(
            key: Key('rule-${group.first.advice.ruleId}'),
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (byRule.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text('${group.first.advice.title} · ${_lowerFirst(group.first.advice.reason)}',
                        style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                for (final (i, t) in group.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 16, color: scheme.outlineVariant),
                  _WeatherTaskTile(task: t),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _WeatherTaskTile extends StatelessWidget {
  const _WeatherTaskTile({required this.task});

  final WeatherTask task;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final n = task.area.plantIds.length;
    return Padding(
      key: Key('weather-task-${task.key}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ZoneDot(task.area.condition),
              const SizedBox(width: 6),
              Flexible(
                child: Text('${task.area.title} · $n cây',
                    style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(task.text,
                style: text.bodyLarge?.copyWith(color: task.done ? scheme.onSurfaceVariant : null)),
          ]),
        ),
        const SizedBox(width: 12),
        if (task.done)
          Row(key: const Key('weather-task-done'), mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check, size: 20, color: scheme.primary),
            const SizedBox(width: 4),
            Text('Đã xong', style: text.labelMedium?.copyWith(color: scheme.primary)),
          ])
        else
          FilledButton.tonal(
            key: Key('weather-done-${task.key}'),
            onPressed: () async {
              final cubit = context.read<CareCubit>();
              final event = await cubit.confirmWeatherTask(task);
              if (event != null && context.mounted) {
                showUndoSnack(context, 'Đã xác nhận: ${task.area.title}', event);
              }
            },
            child: const Text('Xong'),
          ),
      ]),
    );
  }
}

/// Mời bật thông báo một lần, ngay trên S1 (chưa hỏi quyền khi thiết lập lần đầu).
class NotificationPrompt extends StatefulWidget {
  const NotificationPrompt({super.key});

  @override
  State<NotificationPrompt> createState() => _NotificationPromptState();
}

class _NotificationPromptState extends State<NotificationPrompt> {
  late final NotificationService _service = context.read<Repositories>().notifications;
  late final Stream<UserSettings> _settings = context.read<Repositories>().settings.watch();
  bool? _granted;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _service.permissionGranted().then((v) {
      if (mounted) {
        setState(() {
          _granted = v;
          _checked = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Đã bật, hoặc người dùng đã từ chối (đổi trong Cài đặt của máy): không hỏi lại ở đây.
    if (!_checked || _granted != null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<UserSettings>(
      stream: _settings,
      builder: (context, snap) {
        final s = snap.data ?? const UserSettings();
        final time = '${s.digestHour.toString().padLeft(2, '0')}:${s.digestMinute.toString().padLeft(2, '0')}';
        return Card.outlined(
          key: const Key('notification-prompt'),
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Icon(Icons.notifications_none, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Nhận bản tin lúc $time', style: text.titleSmall),
                  Text('Tối đa một thông báo mỗi ngày, chỉ khi có việc.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ]),
              ),
              const SizedBox(width: 12),
              FilledButton(
                key: const Key('enable-notifications'),
                onPressed: () async {
                  final ok = await _service.enable();
                  if (mounted) setState(() => _granted = ok);
                },
                child: const Text('Bật'),
              ),
            ]),
          ),
        );
      },
    );
  }
}
