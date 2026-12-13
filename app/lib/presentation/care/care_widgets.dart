import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/care_overview.dart';
import '../../domain/logic/dates.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/care.dart';
import '../../domain/repositories/repositories.dart';
import 'care_cubit.dart';

/// Tạo [CareCubit] cho người dùng đang đăng nhập và tính lại khi qua ngày mới.
class CareScope extends StatefulWidget {
  const CareScope({super.key, required this.repositories, required this.child, this.clock});

  final Repositories repositories;
  final Widget child;
  final DateTime Function()? clock;

  @override
  State<CareScope> createState() => _CareScopeState();
}

class _CareScopeState extends State<CareScope> with WidgetsBindingObserver {
  late final CareCubit _cubit = CareCubit(widget.repositories, clock: widget.clock);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cubit.refreshDay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(value: _cubit, child: widget.child);
}

/// Thời gian cho phép hoàn tác sau khi ghi (FR3.3).
const undoWindow = Duration(seconds: 5);

/// Báo đã ghi, kèm nút Hoàn tác trong 5 giây.
void showUndoSnack(BuildContext context, String message, CareEvent event) {
  final cubit = context.read<CareCubit>();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: undoWindow,
      // Có nút thì Flutter mặc định giữ thông báo đến khi bấm; ở đây phải tự tắt.
      persist: false,
      action: SnackBarAction(
        label: 'Hoàn tác',
        onPressed: () => cubit.deleteEvent(event.id),
      ),
    ));
}

String loggedMessage(CareEvent e, CareOverview overview, {String? who}) {
  final what = careTaskLabel(e.type).toLowerCase();
  final target = who ?? (e.plantIds.length == 1 ? '1 cây' : '${e.plantIds.length} cây');
  final fert = overview.fertilizerName(e.fertilizerTypeId);
  final day = dateOnly(e.occurredAt) == overview.today ? '' : ' ngày ${formatDate(e.occurredAt)}';
  return 'Đã ghi $what cho $target$day${fert == null ? '' : ' · $fert'}';
}

/// Bón phân ngay với loại phân lần trước, rồi báo kèm Hoàn tác.
Future<void> quickFertilize(BuildContext context, List<String> plantIds, {String? who}) async {
  final cubit = context.read<CareCubit>();
  final event = await cubit.fertilize(plantIds);
  if (event != null && context.mounted) {
    showUndoSnack(context, loggedMessage(event, cubit.state.overview, who: who), event);
  }
}

/// Ghi việc với tuỳ chọn (loại phân, ngày, ghi chú), rồi báo kèm Hoàn tác.
Future<void> logWithOptions(
  BuildContext context, {
  required CareTaskType type,
  required List<String> plantIds,
  String? who,
}) async {
  final cubit = context.read<CareCubit>();
  final options = await showLogOptions(context, type: type, who: who);
  if (options == null || !context.mounted) return;
  final event = await cubit.log(
    type: type,
    plantIds: plantIds,
    fertilizerTypeId: options.fertilizerTypeId,
    note: options.note,
    day: options.day,
  );
  if (event != null && context.mounted) {
    showUndoSnack(context, loggedMessage(event, cubit.state.overview, who: who), event);
  }
}

/// Nút "Xong": chạm để ghi ngay, giữ lâu để chọn loại phân hoặc ghi bù.
class DoneButton extends StatelessWidget {
  const DoneButton({
    super.key,
    required this.onDone,
    required this.onOptions,
    this.label = 'Xong',
    this.filled = false,
  });

  final VoidCallback onDone;
  final VoidCallback onOptions;
  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) => Semantics(
        hint: 'Giữ lâu để chọn loại phân hoặc ngày',
        child: filled
            ? FilledButton(onPressed: onDone, onLongPress: onOptions, child: Text(label))
            : FilledButton.tonal(onPressed: onDone, onLongPress: onOptions, child: Text(label)),
      );
}

class LogOptions {
  const LogOptions({required this.day, this.fertilizerTypeId, this.note});

  final DateTime day;
  final String? fertilizerTypeId;
  final String? note;
}

Future<LogOptions?> showLogOptions(BuildContext context, {required CareTaskType type, String? who}) =>
    showModalBottomSheet<LogOptions>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(
        value: context.read<CareCubit>(),
        child: _LogOptionsSheet(type: type, who: who),
      ),
    );

class _LogOptionsSheet extends StatefulWidget {
  const _LogOptionsSheet({required this.type, this.who});

  final CareTaskType type;

  /// Ghi cho ai, hiện dưới tiêu đề (tên cây hoặc "3 cây ở Ban công").
  final String? who;

  @override
  State<_LogOptionsSheet> createState() => _LogOptionsSheetState();
}

class _LogOptionsSheetState extends State<_LogOptionsSheet> {
  late final _today = context.read<CareCubit>().state.today;
  late DateTime _day = _today;
  late String? _fertilizer = context.read<CareCubit>().state.overview.lastFertilizer?.id;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _isNote => widget.type == CareTaskType.note;

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: _today.subtract(const Duration(days: 365)),
      lastDate: _today,
      helpText: 'Ngày đã làm',
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _addFertilizer() async {
    final name = await showNameDialog(context, title: 'Loại phân mới', hint: 'NPK 20-20-20, phân trùn quế');
    if (name == null || !mounted) return;
    final type = await context.read<CareCubit>().addFertilizerType(name);
    setState(() => _fertilizer = type.id);
  }

  @override
  Widget build(BuildContext context) {
    final types = context.watch<CareCubit>().state.fertilizerTypes.toList()
      ..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
    final yesterday = _today.subtract(const Duration(days: 1));
    Widget dayChip(String label, DateTime d) => ChoiceChip(
          label: Text(label),
          selected: _day == d,
          onSelected: (_) => setState(() => _day = d),
        );
    final isOther = _day != _today && _day != yesterday;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final label = text.labelLarge?.copyWith(color: scheme.onSurfaceVariant);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ghi ${careTaskLabel(widget.type).toLowerCase()}',
                style: text.titleLarge?.copyWith(fontSize: 22, height: 28 / 22)),
            if (widget.who != null)
              Text(widget.who!, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            Text('Ngày làm', style: label),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              dayChip('Hôm nay', _today),
              dayChip('Hôm qua', yesterday),
              ChoiceChip(
                key: const Key('pick-day'),
                label: Text(isOther ? formatDate(_day) : 'Chọn ngày…'),
                selected: isOther,
                onSelected: (_) => _pickDay(),
              ),
            ]),
            if (widget.type == CareTaskType.fertilize) ...[
              const SizedBox(height: 16),
              Text('Loại phân', style: label),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                ChoiceChip(
                  label: const Text('Không ghi'),
                  selected: _fertilizer == null,
                  onSelected: (_) => setState(() => _fertilizer = null),
                ),
                for (final t in types)
                  ChoiceChip(
                    label: Text(t.name),
                    selected: _fertilizer == t.id,
                    onSelected: (_) => setState(() => _fertilizer = t.id),
                  ),
                ActionChip(
                  key: const Key('add-fertilizer'),
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('Loại mới'),
                  onPressed: _addFertilizer,
                ),
              ]),
            ],
            const SizedBox(height: 16),
            TextField(
              key: const Key('log-note'),
              controller: _note,
              autofocus: _isNote,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _isNote ? 'Ghi chú' : 'Ghi chú (không bắt buộc)',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('log-confirm'),
                onPressed: _isNote && _note.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(
                          context,
                          LogOptions(day: _day, fertilizerTypeId: _fertilizer, note: _note.text),
                        ),
                child: Text(_day == _today ? 'Ghi' : 'Ghi bù ngày ${formatDate(_day)}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hộp nhập một tên (loại phân).
Future<String?> showNameDialog(
  BuildContext context, {
  required String title,
  String? initial,
  String? hint,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: title, initial: initial, hint: hint),
    );

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, this.initial, this.hint});

  final String title;
  final String? initial;
  final String? hint;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          key: const Key('name-field'),
          controller: _c,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(hintText: widget.hint),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Huỷ')),
          FilledButton(
            key: const Key('name-save'),
            onPressed: _c.text.trim().isEmpty ? null : () => Navigator.pop(context, _c.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      );
}

/// Kết quả chọn chu kỳ: số ngày, hoặc null trong [days] để bỏ lịch riêng.
class IntervalChoice {
  const IntervalChoice(this.days);

  final int? days;
}

/// Chọn chu kỳ bón phân. [inheritedLabel] mô tả chu kỳ dùng khi bỏ lịch riêng,
/// ví dụ "Theo vùng (10 ngày)" hoặc "Mặc định (14 ngày)".
Future<IntervalChoice?> showIntervalDialog(
  BuildContext context, {
  required String title,
  required int? current,
  required String? inheritedLabel,
}) =>
    showDialog<IntervalChoice>(
      context: context,
      builder: (_) => _IntervalDialog(title: title, current: current, inheritedLabel: inheritedLabel),
    );

class _IntervalDialog extends StatefulWidget {
  const _IntervalDialog({required this.title, required this.current, required this.inheritedLabel});

  final String title;
  final int? current;
  /// Null: không có chu kỳ để kế thừa (chu kỳ mặc định trong Cài đặt).
  final String? inheritedLabel;

  @override
  State<_IntervalDialog> createState() => _IntervalDialogState();
}

class _IntervalDialogState extends State<_IntervalDialog> {
  static const _presets = [7, 10, 14, 21, 30];
  late int? _days = widget.current;
  late final _custom = TextEditingController(
      text: widget.current != null && !_presets.contains(widget.current) ? '${widget.current}' : '');

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.inheritedLabel case final inherited?) ...[
              ChoiceChip(
                key: const Key('interval-inherit'),
                label: Text(inherited),
                selected: _days == null,
                onSelected: (_) => setState(() {
                  _days = null;
                  _custom.clear();
                }),
              ),
              const SizedBox(height: 8),
            ],
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final d in _presets)
                ChoiceChip(
                  key: Key('interval-$d'),
                  label: Text('$d ngày'),
                  selected: _days == d,
                  onSelected: (_) => setState(() {
                    _days = d;
                    _custom.clear();
                  }),
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              key: const Key('interval-custom'),
              controller: _custom,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Số ngày khác', suffixText: 'ngày'),
              onChanged: (v) {
                final n = int.tryParse(v.trim());
                setState(() => _days = n != null && n > 0 && n <= 365 ? n : _days);
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Huỷ')),
          FilledButton(
            key: const Key('interval-save'),
            // Không có chu kỳ để kế thừa thì phải chọn một số ngày.
            onPressed: widget.inheritedLabel == null && _days == null
                ? null
                : () => Navigator.pop(context, IntervalChoice(_days)),
            child: const Text('Lưu'),
          ),
        ],
      );
}

/// Dòng mô tả hạn bón, ví dụ "Quá hạn 3 ngày", "Đến hạn hôm nay", "Chưa bón lần nào".
String dueLabel(int daysOverdue, DateTime? lastDoneAt) {
  if (lastDoneAt == null) return 'Chưa bón lần nào';
  if (daysOverdue > 0) return 'Quá hạn $daysOverdue ngày';
  if (daysOverdue == 0) return 'Đến hạn hôm nay';
  return 'Còn ${-daysOverdue} ngày';
}

/// Dấu quá hạn nhỏ, dùng trên thẻ cây và chậu trên sơ đồ.
class OverdueDot extends StatelessWidget {
  const OverdueDot({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.error,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      );
}
