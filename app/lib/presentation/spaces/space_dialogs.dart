import 'package:flutter/material.dart';

import '../../domain/models/space.dart';

/// Màu của từng loại vùng trên sơ đồ, dùng chung cho chú giải.
Color conditionColor(ZoneCondition c) => switch (c) {
  ZoneCondition.covered => const Color(0xFF8D6E63), // nâu: mái che
  ZoneCondition.rainExposed => const Color(0xFF29B6F6), // xanh nước: hứng mưa
  ZoneCondition.indoor => const Color(0xFFFFB300), // vàng: trong nhà
};

class SpaceFormResult {
  const SpaceFormResult(this.name, this.shape, this.defaultCondition);

  final String name;
  final SpaceShape shape;
  final ZoneCondition defaultCondition;
}

/// Tạo hoặc sửa không gian: tên, hình dạng khung, điều kiện phần chưa vẽ vùng.
Future<SpaceFormResult?> showSpaceForm(
  BuildContext context, {
  Space? existing,
}) => showDialog<SpaceFormResult>(
  context: context,
  builder: (_) => _SpaceFormDialog(existing: existing),
);

class _SpaceFormDialog extends StatefulWidget {
  const _SpaceFormDialog({this.existing});

  final Space? existing;

  @override
  State<_SpaceFormDialog> createState() => _SpaceFormDialogState();
}

class _SpaceFormDialogState extends State<_SpaceFormDialog> {
  late final _name = TextEditingController(
    text: widget.existing?.name ?? 'Ban công',
  );
  late SpaceShape _shape = widget.existing?.shape ?? SpaceShape.wide;
  late ZoneCondition _default =
      widget.existing?.defaultCondition ?? ZoneCondition.rainExposed;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Không gian mới' : 'Sửa không gian'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('space-name'),
            controller: _name,
            autofocus: widget.existing == null,
            decoration: const InputDecoration(
              labelText: 'Tên',
              hintText: 'Ban công, phòng khách, nhà lưới',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Text('Hình dạng'),
          const SizedBox(height: 8),
          SegmentedButton<SpaceShape>(
            segments: [
              for (final s in SpaceShape.values)
                ButtonSegment(value: s, label: Text(s.label)),
            ],
            selected: {_shape},
            onSelectionChanged: (v) => setState(() => _shape = v.single),
          ),
          const SizedBox(height: 16),
          const Text('Phần chưa vẽ vùng là'),
          RadioGroup<ZoneCondition>(
            groupValue: _default,
            onChanged: (v) => setState(() => _default = v!),
            child: Column(
              children: [
                for (final c in ZoneCondition.values)
                  RadioListTile<ZoneCondition>(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: c,
                    title: Text(conditionLabel(c)),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Huỷ'),
      ),
      FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                SpaceFormResult(_name.text.trim(), _shape, _default),
              ),
        child: const Text('Lưu'),
      ),
    ],
  );
}

/// Kết quả chọn khi chạm vào một vùng: đổi loại, hoặc xoá vùng.
sealed class ZoneChoice {
  const ZoneChoice();
}

class PickCondition extends ZoneChoice {
  const PickCondition(this.condition);

  final ZoneCondition condition;
}

class DeleteZone extends ZoneChoice {
  const DeleteZone();
}

/// Ghi bón phân cho mọi cây đang nuôi trong vùng (một bản ghi).
class FertilizeZone extends ZoneChoice {
  const FertilizeZone();
}

/// Đặt chu kỳ bón phân cho cả vùng.
class EditZoneInterval extends ZoneChoice {
  const EditZoneInterval();
}

/// Mô tả ngắn của từng loại vùng, hiện khi chọn loại cho vùng mới.
String conditionHint(ZoneCondition c) => switch (c) {
  ZoneCondition.covered => 'Có mái, mưa không rơi thẳng vào chậu',
  ZoneCondition.rainExposed => 'Mưa rơi thẳng vào chậu',
  ZoneCondition.indoor => 'Trong nhà, không chịu mưa nắng',
};

/// Ô màu của một loại vùng, giống chú giải trên sơ đồ.
class ConditionSwatch extends StatelessWidget {
  const ConditionSwatch(this.condition, {super.key, this.size = 24});

  final ZoneCondition condition;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = conditionColor(condition);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.withValues(alpha: 0.5), Theme.of(context).colorScheme.surface),
        border: Border.all(color: c, width: 2),
      ),
    );
  }
}

/// Tấm chọn loại vùng. [current] null nghĩa là vùng vừa vẽ: hiện ba lựa chọn
/// kèm mô tả. Có [current] thì là vùng đã có: đổi loại, việc bón phân, xoá.
Future<ZoneChoice?> showZoneSheet(
  BuildContext context, {
  required String title,
  ZoneCondition? current,
  bool allowDelete = false,
  int? plantCount,
  String? intervalLabel,
}) => showModalBottomSheet<ZoneChoice>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    const pad = EdgeInsets.symmetric(horizontal: 24);
    final children = <Widget>[
      Padding(padding: pad, child: Text(title, style: text.titleLarge)),
    ];
    if (current == null) {
      children.addAll([
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
          child: Text('Lời khuyên mưa, nắng cho cây trong vùng dựa vào lựa chọn này.',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ),
        for (final c in ZoneCondition.values)
          ListTile(
            key: Key('zone-pick-${c.name}'),
            contentPadding: pad,
            leading: ConditionSwatch(c),
            title: Text(conditionLabel(c)),
            subtitle: Text(conditionHint(c)),
            onTap: () => Navigator.pop(context, PickCondition(c)),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Huỷ')),
          ),
        ),
      ]);
    } else {
      children.addAll([
        if (plantCount != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 2, 24, 0),
            child: Text('$plantCount cây trong vùng',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Text('Loại vùng', style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
        ),
        Padding(
          padding: pad,
          child: SegmentedButton<ZoneCondition>(
            key: const Key('zone-condition'),
            segments: [
              for (final c in ZoneCondition.values)
                ButtonSegment(value: c, label: Text(conditionLabel(c), maxLines: 1, softWrap: false)),
            ],
            selected: {current},
            showSelectedIcon: true,
            onSelectionChanged: (v) {
              if (v.single != current) Navigator.pop(context, PickCondition(v.single));
            },
          ),
        ),
        const SizedBox(height: 12),
        if (plantCount != null)
          ListTile(
            key: const Key('zone-fertilize'),
            contentPadding: pad,
            leading: const Icon(Icons.water_drop_outlined),
            title: const Text('Ghi bón phân cho cả vùng'),
            subtitle: Text(plantCount > 0 ? '$plantCount cây, tính là bón hôm nay' : 'Chưa có cây nào trong vùng'),
            enabled: plantCount > 0,
            onTap: () => Navigator.pop(context, const FertilizeZone()),
          ),
        if (intervalLabel != null)
          ListTile(
            key: const Key('zone-interval'),
            contentPadding: pad,
            leading: const Icon(Icons.calendar_today_outlined),
            title: const Text('Chu kỳ bón phân của vùng'),
            subtitle: Text(intervalLabel),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, const EditZoneInterval()),
          ),
        if (allowDelete) ...[
          const Divider(indent: 24, endIndent: 24),
          ListTile(
            key: const Key('zone-delete'),
            contentPadding: pad,
            iconColor: scheme.error,
            textColor: scheme.error,
            leading: const Icon(Icons.delete_outline),
            title: const Text('Xoá vùng này'),
            subtitle: Text('Cây vẫn ở chỗ cũ, theo loại của phần còn lại',
                style: TextStyle(color: scheme.onSurfaceVariant)),
            onTap: () => Navigator.pop(context, const DeleteZone()),
          ),
        ],
        const SizedBox(height: 8),
      ]);
    }
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  },
);

class ShelfFormResult {
  const ShelfFormResult(this.name, this.tierCount);

  final String name;
  final int tierCount;
}

/// Kệ thường có 2–3 tầng (K7); cho phép 1–6.
Future<ShelfFormResult?> showShelfForm(
  BuildContext context, {
  String? name,
  int? tierCount,
}) => showDialog<ShelfFormResult>(
  context: context,
  builder: (_) => _ShelfFormDialog(name: name, tierCount: tierCount),
);

class _ShelfFormDialog extends StatefulWidget {
  const _ShelfFormDialog({this.name, this.tierCount});

  final String? name;
  final int? tierCount;

  @override
  State<_ShelfFormDialog> createState() => _ShelfFormDialogState();
}

class _ShelfFormDialogState extends State<_ShelfFormDialog> {
  late final _name = TextEditingController(text: widget.name ?? 'Kệ');
  late int _tiers = widget.tierCount ?? 3;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.name == null ? 'Kệ mới' : 'Sửa kệ'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const Key('shelf-name'),
          controller: _name,
          decoration: const InputDecoration(labelText: 'Tên kệ'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Text('Số tầng')),
            IconButton(
              tooltip: 'Bớt tầng',
              onPressed: _tiers > 1 ? () => setState(() => _tiers--) : null,
              icon: const Icon(Icons.remove),
            ),
            Text('$_tiers', key: const Key('tier-count')),
            IconButton(
              tooltip: 'Thêm tầng',
              onPressed: _tiers < 6 ? () => setState(() => _tiers++) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (widget.tierCount != null && _tiers < widget.tierCount!)
          const Text('Cây trên các tầng bị bỏ sẽ về khay "Chưa đặt".'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Huỷ'),
      ),
      FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                ShelfFormResult(_name.text.trim(), _tiers),
              ),
        child: const Text('Lưu'),
      ),
    ],
  );
}

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Xoá'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
