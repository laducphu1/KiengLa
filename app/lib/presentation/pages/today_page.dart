import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/care_overview.dart';
import '../../domain/logic/due_calculator.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/care.dart';
import '../../domain/repositories/repositories.dart';
import '../care/care_cubit.dart';
import '../care/care_widgets.dart';
import '../common/plant_photo.dart';
import '../plant_detail/plant_detail_page.dart';
import 'today_weather.dart';

const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];

String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// S1 Hôm nay: tóm tắt việc, thời tiết, việc theo thời tiết theo chỗ, việc bón
/// phân gom theo chỗ đặt, những việc đã làm. Theo bản thiết kế "Kiểng lá — màn Hôm nay".
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<CareCubit>();
    final state = cubit.state;
    final o = state.overview;
    final now = cubit.now();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final weatherTasks = o.weatherTasks(now);
    final pending = weatherTasks.where((t) => !t.done).length + o.dueFertilize.length;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        centerTitle: false,
        titleSpacing: 16,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_weekdays[o.today.weekday - 1]}, ${formatDate(o.today)} · ${_hm(now)}',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          Text('Hôm nay', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
        ]),
      ),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Progress(pending: pending, done: o.doneToday.length),
                const NotificationPrompt(),
                WeatherCard(state: state, now: now),
                if (weatherTasks.isNotEmpty) WeatherTasksSection(tasks: weatherTasks),
                if (o.fertilize.isEmpty)
                  const _Hint('Thêm cây vào bộ sưu tập để bắt đầu nhắc bón phân.')
                else if (o.dueGroups.isEmpty)
                  _NothingDue(overview: o, allDone: pending == 0)
                else ...[
                  _SectionHeader(overview: o),
                  if (o.fertilizeNote(now) case final note?) _FertilizeNote(note),
                  for (final g in o.dueGroups) _GroupCard(group: g, overview: o),
                  const _Hint('Giữ nút Xong để đổi loại phân hoặc ghi bù ngày trước.'),
                ],
                if (o.doneToday.isNotEmpty) _DoneToday(overview: o),
              ],
            ),
    );
  }
}

/// "5 việc · đã xong 1" và thanh tiến độ.
class _Progress extends StatelessWidget {
  const _Progress({required this.pending, required this.done});

  final int pending;
  final int done;

  @override
  Widget build(BuildContext context) {
    final total = pending + done;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final label = total == 0
        ? 'Chưa có việc'
        : pending == 0
            ? '$total việc · đã xong hết'
            : '$total việc · đã xong $done';
    return Padding(
      key: const Key('today-progress'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(children: [
        Text(label, style: text.bodyMedium),
        if (total > 0) ...[
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: done / total,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHigh,
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.overview});

  final CareOverview overview;

  @override
  Widget build(BuildContext context) {
    final fert = overview.lastFertilizer?.name;
    final count = overview.dueFertilize.length;
    return TodaySectionHeader('Bón phân',
        trailing: '$count cây đến hạn · ${fert ?? 'chưa chọn loại phân'}');
  }
}

class _FertilizeNote extends StatelessWidget {
  const _FertilizeNote(this.note);

  final String note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('fertilize-note'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.umbrella_outlined, size: 20, color: scheme.tertiary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(note, style: text.bodyMedium),
            Text('Đã bón rồi thì vẫn ghi bình thường.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        ),
      ]),
    );
  }
}

/// Không còn cây đến hạn bón: khen khi đã xong hết, nếu không thì chỉ báo lần tới.
class _NothingDue extends StatelessWidget {
  const _NothingDue({required this.overview, required this.allDone});

  final CareOverview overview;
  final bool allDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final next = overview.nextFertilize;
    final nextLine = next == null ? null : 'Lần bón tới: ${formatDate(next.date)} · ${next.count} cây';
    if (!allDone) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: Text(
          ['Không có cây nào cần bón phân hôm nay.', ?nextLine].join(' '),
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return Container(
      key: const Key('all-done'),
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(Icons.eco_outlined, size: 40, color: scheme.onPrimaryContainer),
        const SizedBox(height: 8),
        Text(overview.doneToday.isEmpty ? 'Hôm nay không có việc' : 'Xong việc hôm nay',
            style: text.titleMedium?.copyWith(color: scheme.onPrimaryContainer)),
        if (nextLine != null) ...[
          const SizedBox(height: 4),
          Text(nextLine, style: text.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
        ],
      ]),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, required this.overview});

  final DueGroup group;
  final CareOverview overview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final many = group.tasks.length > 1;
    final condition = overview.areas.where((a) => a.key == group.key).firstOrNull?.condition;
    return Card(
      key: Key('group-${group.key}'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
              child: Row(children: [
                if (condition != null) ...[ZoneDot(condition), const SizedBox(width: 8)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.title, style: text.titleSmall),
                      Text('${group.tasks.length} cây',
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (many)
                  DoneButton(
                    key: Key('done-group-${group.key}'),
                    label: 'Xong cả nhóm',
                    filled: true,
                    onDone: () => quickFertilize(context, group.plantIds, who: '${group.tasks.length} cây ở ${group.title}'),
                    onOptions: () => logWithOptions(context,
                        type: CareTaskType.fertilize,
                        plantIds: group.plantIds,
                        who: '${group.tasks.length} cây ở ${group.title}'),
                  ),
              ]),
            ),
            for (final t in group.tasks) _TaskTile(task: t, overview: overview),
          ],
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.overview});

  final DueTask task;
  final CareOverview overview;

  @override
  Widget build(BuildContext context) {
    final plant = overview.plant(task.plantId);
    if (plant == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final who = plant.cultivarName;
    return InkWell(
      key: Key('task-${plant.id}'),
      onTap: () => openPlantDetail(context, plant.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 48, height: 48, child: PlantPhoto(photoPath: plant.photoPath, size: PhotoSize.thumb)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(plant.cultivarName, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyLarge),
              Text(
                '${plant.code} · ${dueLabel(task.daysOverdue, task.lastDoneAt)}',
                style: text.bodyMedium?.copyWith(
                    color: task.daysOverdue > 0 ? scheme.error : scheme.onSurfaceVariant),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          DoneButton(
            key: Key('done-${plant.id}'),
            onDone: () => quickFertilize(context, [plant.id], who: who),
            onOptions: () => logWithOptions(context,
                type: CareTaskType.fertilize, plantIds: [plant.id], who: who),
          ),
        ]),
      ),
    );
  }
}

class _DoneToday extends StatelessWidget {
  const _DoneToday({required this.overview});

  final CareOverview overview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodaySectionHeader('Đã làm hôm nay', trailing: '${overview.doneToday.length} việc'),
        for (final e in overview.doneToday)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(_describe(e), style: text.bodyMedium)),
              const SizedBox(width: 12),
              Text(_hm(e.occurredAt), style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          ),
      ],
    );
  }

  String _describe(CareEvent e) {
    final names = [for (final id in e.plantIds) overview.plant(id)?.cultivarName ?? 'cây đã xoá'];
    final who = names.length == 1 ? names.single : '${names.length} cây';
    final fert = overview.fertilizerName(e.fertilizerTypeId);
    return '${careTaskLabel(e.type)} · $who${fert == null ? '' : ' · $fert'}';
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
