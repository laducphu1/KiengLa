import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/care_overview.dart';
import '../../domain/logic/due_calculator.dart';
import '../../domain/models/care.dart';
import '../../domain/models/plant.dart';
import '../care/care_cubit.dart';
import '../care/care_widgets.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String _dayMonth(DateTime d) => '${_two(d.day)}/${_two(d.month)}';
String _time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

const _taskIcons = {
  CareTaskType.water: Icons.water_drop_outlined,
  CareTaskType.fertilize: Icons.eco_outlined,
  CareTaskType.spray: Icons.bug_report_outlined,
  CareTaskType.repot: Icons.yard_outlined,
  CareTaskType.check: Icons.search,
  CareTaskType.note: Icons.edit_note,
};

/// Phần chăm sóc trên S3: thẻ bón phân, ghi việc khác, nhật ký theo tháng.
class CareSection extends StatelessWidget {
  const CareSection({super.key, required this.plant});

  final Plant plant;

  @override
  Widget build(BuildContext context) {
    final o = context.watch<CareCubit>().state.overview;
    final status = o.fertilize[plant.id];
    final journal = o.journalFor(plant.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plant.isAlive && status != null)
          _FertilizeCard(plant: plant, status: status, overview: o, journal: journal),
        if (plant.isAlive) _QuickLog(plant: plant),
        _Journal(plant: plant, journal: journal, overview: o),
      ],
    );
  }
}

class _FertilizeCard extends StatelessWidget {
  const _FertilizeCard({
    required this.plant,
    required this.status,
    required this.overview,
    required this.journal,
  });

  final Plant plant;
  final PlantCareStatus status;
  final CareOverview overview;
  final List<CareEvent> journal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final last = status.lastDoneAt;
    final source = switch (status.source) {
      IntervalSource.plant => 'riêng cây này',
      IntervalSource.zone => 'theo vùng',
      IntervalSource.defaults => 'mặc định',
    };
    final days = status.daysOverdue;
    final headline = switch (days) {
      > 0 => 'Quá hạn $days ngày',
      0 => 'Đến hạn hôm nay',
      _ => 'Còn ${-days} ngày',
    };
    final lastFert = journal
        .where((e) => e.type == CareTaskType.fertilize && e.fertilizerTypeId != null)
        .map((e) => overview.fertilizerName(e.fertilizerTypeId))
        .firstOrNull;
    final sub = [
      last == null ? 'Chưa bón lần nào' : 'Lần gần nhất ${_dayMonth(last)}',
      if (last != null && lastFert != null) lastFert,
      if (days < 0) 'lần tới ${_dayMonth(status.nextDue)}',
    ].join(' · ');
    final who = plant.cultivarName;
    void options() =>
        logWithOptions(context, type: CareTaskType.fertilize, plantIds: [plant.id], who: who);
    return Card(
      key: const Key('fertilize-status'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: scheme.surfaceContainerLow,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.eco_outlined, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text('Bón phân', style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(width: 12),
              // Chữ to hoặc "riêng cây này" có thể dài: xuống dòng, canh phải.
              Expanded(
                child: Text('Mỗi ${status.intervalDays} ngày · $source',
                    textAlign: TextAlign.end,
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(
              headline,
              key: const Key('fertilize-headline'),
              style: text.titleLarge?.copyWith(
                fontSize: 22,
                height: 28 / 22,
                color: days > 0 ? scheme.error : scheme.onSurface,
              ),
            ),
            Text(sub, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Semantics(
                onLongPressHint: 'Ghi bù hoặc chọn loại phân',
                child: status.isDue
                    ? FilledButton.icon(
                        key: const Key('log-fertilize'),
                        onPressed: () => quickFertilize(context, [plant.id], who: who),
                        onLongPress: options,
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Bón phân hôm nay'),
                      )
                    : FilledButton.tonalIcon(
                        key: const Key('log-fertilize'),
                        onPressed: () => quickFertilize(context, [plant.id], who: who),
                        onLongPress: options,
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Bón phân hôm nay'),
                      ),
              ),
              TextButton.icon(
                key: const Key('fertilize-interval'),
                onPressed: () => _editInterval(context),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Đổi chu kỳ'),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _editInterval(BuildContext context) async {
    final cubit = context.read<CareCubit>();
    final zoneId = overview.zoneIdOf(plant.id);
    final zoneDays = zoneId == null ? null : overview.zoneInterval(zoneId);
    final choice = await showIntervalDialog(
      context,
      title: 'Chu kỳ bón phân của ${plant.cultivarName}',
      current: status.source == IntervalSource.plant ? status.intervalDays : null,
      inheritedLabel: zoneDays != null ? 'Theo vùng ($zoneDays ngày)' : 'Mặc định (${overview.defaultFertilizeDays} ngày)',
    );
    if (choice == null) return;
    await cubit.setFertilizeInterval(PlantTarget(plant.id), choice.days);
  }
}

/// Các việc khác ngoài bón phân (bón phân đã có nút riêng trên thẻ).
class _QuickLog extends StatelessWidget {
  const _QuickLog({required this.plant});

  final Plant plant;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final who = plant.cultivarName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ghi việc khác', style: text.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final type in CareTaskType.values)
              if (type != CareTaskType.fertilize)
                OutlinedButton.icon(
                  key: Key('log-${type.name}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(color: scheme.outlineVariant),
                    foregroundColor: scheme.onSurface,
                    iconColor: scheme.primary,
                  ),
                  icon: Icon(_taskIcons[type], size: 18),
                  label: Text(careTaskLabel(type)),
                  // Ghi chú cần chữ nên luôn mở bảng tuỳ chọn.
                  onPressed: type == CareTaskType.note
                      ? () => logWithOptions(context, type: type, plantIds: [plant.id], who: who)
                      : () => _quick(context, type),
                  onLongPress: () => logWithOptions(context, type: type, plantIds: [plant.id], who: who),
                ),
          ]),
          const SizedBox(height: 8),
          Text('Chạm để ghi hôm nay · giữ lâu để ghi bù hoặc thêm ghi chú',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Future<void> _quick(BuildContext context, CareTaskType type) async {
    final cubit = context.read<CareCubit>();
    final event = await cubit.log(type: type, plantIds: [plant.id]);
    if (event != null && context.mounted) {
      showUndoSnack(context, loggedMessage(event, cubit.state.overview, who: plant.cultivarName), event);
    }
  }
}

/// Nhật ký mới nhất trước, nhóm theo tháng; mặc định hiện vài ghi chép gần nhất.
class _Journal extends StatefulWidget {
  const _Journal({required this.plant, required this.journal, required this.overview});

  final Plant plant;
  final List<CareEvent> journal;
  final CareOverview overview;

  @override
  State<_Journal> createState() => _JournalState();
}

class _JournalState extends State<_Journal> {
  static const _initial = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final journal = widget.journal;
    final shown = _all ? journal : journal.take(_initial).toList();
    final hidden = journal.length - shown.length;

    final groups = <(String, List<CareEvent>)>[];
    for (final e in shown) {
      final label = 'Tháng ${e.occurredAt.month}/${e.occurredAt.year}';
      if (groups.isEmpty || groups.last.$1 != label) groups.add((label, []));
      groups.last.$2.add(e);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text('Nhật ký', style: text.titleMedium)),
            if (journal.isNotEmpty)
              Text('${journal.length} ghi chép', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ]),
          if (journal.isEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.plant.isAlive
                    ? 'Chưa có ghi chép. Mỗi lần chạm Xong ở Hôm nay hoặc các nút ở trên đều ghi vào đây.'
                    : 'Chưa có ghi chép.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          for (final (month, events) in groups) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(month, style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            for (final (i, e) in events.indexed)
              _JournalRow(
                event: e,
                plantId: widget.plant.id,
                overview: widget.overview,
                last: i == events.length - 1,
              ),
          ],
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('journal-more'),
                onPressed: () => setState(() => _all = true),
                child: Text('Xem thêm $hidden ghi chép'),
              ),
            ),
          if (journal.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Giữ lâu một ghi chép để xoá.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}

class _JournalRow extends StatelessWidget {
  const _JournalRow({
    required this.event,
    required this.plantId,
    required this.overview,
    required this.last,
  });

  final CareEvent event;
  final String plantId;
  final CareOverview overview;

  /// Ghi chép cuối của tháng thì không vẽ đường nối xuống.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final e = event;
    final fert = e.type == CareTaskType.fertilize && e.fertilizerTypeId != null
        ? (overview.fertilizerName(e.fertilizerTypeId) ?? 'loại phân đã xoá')
        : null;
    final others = e.plantIds.length - 1;
    final details = [
      '${_dayMonth(e.occurredAt)} ${_time(e.occurredAt)}',
      if (others > 0) 'cùng $others cây khác',
      if (e.source == CareEventSource.digest) 'từ bản tin',
    ].join(' · ');
    return Semantics(
      onLongPressHint: 'Xoá ghi chép',
      child: InkWell(
        key: Key('journal-${e.id}'),
        borderRadius: BorderRadius.circular(8),
        onLongPress: () => _delete(context),
        child: Stack(children: [
          if (!last)
            Positioned(
              left: 17,
              top: 44,
              bottom: -4,
              width: 2,
              child: ColoredBox(color: scheme.outlineVariant),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: scheme.secondaryContainer, shape: BoxShape.circle),
                  child: Icon(_taskIcons[e.type], size: 18, color: scheme.onSecondaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text([careTaskLabel(e.type), ?fert].join(' · '), style: text.bodyLarge),
                        Text(details, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                        if (e.note case final note? when note.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(note, style: text.bodyMedium),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final cubit = context.read<CareCubit>();
    final shared = event.plantIds.length > 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Xoá ghi chép ${careTaskLabel(event.type).toLowerCase()} ngày ${_dayMonth(event.occurredAt)}?'),
        content: Text(shared
            ? 'Ghi chép này gồm ${event.plantIds.length} cây; xoá sẽ xoá cho cả ${event.plantIds.length} cây.'
            : 'Không khôi phục được.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          FilledButton(
            key: const Key('journal-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) await cubit.deleteEvent(event.id);
  }
}
