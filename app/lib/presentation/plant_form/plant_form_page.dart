import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/photos/photo_processing.dart';
import '../../domain/logic/dates.dart';
import '../../domain/logic/plant_code.dart';
import '../../domain/logic/quick_place.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../common/plant_photo.dart';
import '../plant_detail/plant_detail_page.dart';
import '../shell/nav_cubit.dart';
import '../spaces/space_dialogs.dart';
import 'plant_form_cubit.dart';

/// Mở màn Thêm cây (S5) hoặc Sửa cây. Trả về mã cây khi đã lưu.
Future<String?> openPlantForm(BuildContext context, {Plant? existing}) {
  // Màn mới nằm ngoài khung tab; nhớ NavCubit để "Xem hồ sơ cây" mở được Không gian.
  final nav = context.read<NavCubit?>();
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => BlocProvider(
        create: (_) => PlantFormCubit(
          repositories: context.read<Repositories>(),
          processor: context.read<PhotoProcessor>(),
          existing: existing,
        ),
        child: PlantFormPage(nav: nav),
      ),
    ),
  );
}

enum _AfterSave { done, another, view }

class PlantFormPage extends StatefulWidget {
  const PlantFormPage({super.key, this.nav});

  final NavCubit? nav;

  @override
  State<PlantFormPage> createState() => _PlantFormPageState();
}

class _PlantFormPageState extends State<PlantFormPage> {
  // Tạo một lần: biểu mẫu dựng lại sau mỗi phím gõ, không được đăng ký lại.
  late final Stream<List<Plant>> _plants = context.read<Repositories>().plants.watchAll();
  late final Stream<List<Space>> _spaces = context.read<Repositories>().spaces.watchAll();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    return StreamBuilder<List<Plant>>(
      stream: _plants,
      builder: (context, plantsSnap) => StreamBuilder<List<Space>>(
        stream: _spaces,
        builder: (context, spacesSnap) {
          final plants = plantsSnap.data ?? const <Plant>[];
          final options = placeOptions(spacesSnap.data ?? const <Space>[]);
          return BlocConsumer<PlantFormCubit, PlantFormState>(
            listenWhen: (a, b) => a.savedCode != b.savedCode || a.error != b.error,
            listener: (context, state) => _onSavedOrError(context, state),
            builder: (context, state) => Scaffold(
              appBar: AppBar(title: Text(cubit.isEditing ? 'Sửa cây' : 'Thêm cây')),
              body: KeyedSubtree(
                // "Thêm cây khác" làm mới cả biểu mẫu, kể cả chữ trong các ô.
                key: ValueKey(state.generation),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _PhotoField(state: state),
                    const SizedBox(height: 20),
                    _CultivarField(initial: state.cultivarName, plants: plants),
                    const SizedBox(height: 20),
                    _PurchaseDateField(date: state.purchaseDate),
                    if (!cubit.isEditing && options.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _PlaceField(options: options, selected: state.place),
                    ],
                    const SizedBox(height: 20),
                    _CodeLine(
                      text: cubit.isEditing
                          ? 'Mã ${cubit.existing!.code} · không đổi khi sửa'
                          : null,
                      nextCode: nextPlantCode(plants.map((p) => p.code)),
                    ),
                    const SizedBox(height: 12),
                    _OptionalFields(initiallyExpanded: cubit.isEditing),
                  ],
                ),
              ),
              bottomNavigationBar: _SaveBar(state: state, editing: cubit.isEditing),
            ),
          );
        },
      ),
    );
  }

  Future<void> _onSavedOrError(BuildContext context, PlantFormState state) async {
    final cubit = context.read<PlantFormCubit>();
    if (state.error != null && state.savedCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.error!)));
      return;
    }
    final code = state.savedCode;
    if (code == null) return;
    final navigator = Navigator.of(context);
    if (cubit.isEditing) {
      navigator.pop(code);
      return;
    }
    final choice = await _showSavedSheet(
      context,
      name: state.cultivarName.trim(),
      code: code,
      place: state.place?.label,
    );
    if (!mounted) return;
    switch (choice) {
      case _AfterSave.another:
        cubit.startAnother();
      case _AfterSave.view:
        navigator.pushReplacement(MaterialPageRoute(
          builder: (_) => PlantDetailPage(plantId: state.savedId!, nav: widget.nav),
        ));
      case _AfterSave.done || null:
        navigator.pop(code);
    }
  }
}

/// Báo đã lưu, mã to để ghi lên thẻ chậu; cho thêm cây tiếp hoặc xem hồ sơ.
Future<_AfterSave?> _showSavedSheet(
  BuildContext context, {
  required String name,
  required String code,
  required String? place,
}) =>
    showModalBottomSheet<_AfterSave>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final text = Theme.of(context).textTheme;
        final scheme = Theme.of(context).colorScheme;
        final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              key: const Key('saved-sheet'),
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: const Icon(Icons.check, size: 28),
                ),
                const SizedBox(height: 16),
                Text('Đã lưu $name',
                    textAlign: TextAlign.center,
                    style: text.titleLarge?.copyWith(fontSize: 22, height: 28 / 22)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.onSurface, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    code,
                    style: const TextStyle(
                      fontSize: 32,
                      height: 40 / 32,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Ghi mã này lên thẻ chậu. Tìm cây bằng mã nhanh hơn gõ tên.',
                    textAlign: TextAlign.center, style: muted),
                const SizedBox(height: 4),
                Text(place == null ? 'Chưa đặt chỗ · đặt trong Không gian sau' : 'Đặt ở $place',
                    textAlign: TextAlign.center, style: muted),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('saved-done'),
                  onPressed: () => Navigator.pop(context, _AfterSave.done),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: const Text('Xong'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  key: const Key('saved-another'),
                  onPressed: () => Navigator.pop(context, _AfterSave.another),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Thêm cây khác'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('saved-view'),
                  onPressed: () => Navigator.pop(context, _AfterSave.view),
                  child: const Text('Xem hồ sơ cây'),
                ),
              ],
            ),
          ),
        );
      },
    );

class _PhotoField extends StatelessWidget {
  const _PhotoField({required this.state});

  final PlantFormState state;

  Future<void> _pick(BuildContext context, PhotoPickSource source) async {
    final cubit = context.read<PlantFormCubit>();
    try {
      final raw = await context.read<PhotoPicker>().pick(source);
      if (raw != null) await cubit.photoPicked(raw);
    } on PlatformException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.code.contains('access_denied')
            ? 'Ứng dụng chưa được phép dùng camera hoặc thư viện ảnh. Hãy bật trong Cài đặt của máy.'
            : 'Không mở được camera hoặc thư viện ảnh.'),
      ));
    }
  }

  Future<void> _change(BuildContext context) async {
    final source = await showModalBottomSheet<PhotoPickSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(context, PhotoPickSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              subtitle: const Text('Ví dụ ảnh người bán gửi qua Zalo'),
              onTap: () => Navigator.pop(context, PhotoPickSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null && context.mounted) await _pick(context, source);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final Widget content;
    if (state.processingPhoto) {
      content = const Center(child: CircularProgressIndicator());
    } else if (state.hasPhoto) {
      content = Stack(fit: StackFit.expand, children: [
        state.newPhoto != null
            ? Image.memory(state.newPhoto!.main, fit: BoxFit.cover)
            : PlantPhoto(photoPath: state.existingPhotoPath, size: PhotoSize.main),
        Positioned(
          right: 12,
          bottom: 12,
          child: FilledButton.icon(
            key: const Key('photo-change'),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.surface.withValues(alpha: 0.88),
              foregroundColor: scheme.onSurface,
            ),
            onPressed: () => _change(context),
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: const Text('Đổi ảnh'),
          ),
        ),
      ]);
    } else {
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_camera_outlined, size: 40, color: scheme.primary),
            const SizedBox(height: 8),
            Text('Ảnh cây', style: text.titleMedium),
            Text('Chụp ngay, hoặc lấy ảnh người bán gửi qua Zalo',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              FilledButton.tonalIcon(
                key: const Key('photo-camera'),
                onPressed: () => _pick(context, PhotoPickSource.camera),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Chụp ảnh'),
              ),
              OutlinedButton.icon(
                key: const Key('photo-gallery'),
                onPressed: () => _pick(context, PhotoPickSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Thư viện'),
              ),
            ]),
          ],
        ),
      );
    }
    return ClipRRect(
      key: const Key('photo-field'),
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 268,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: state.hasPhoto ? scheme.surfaceContainerHighest : scheme.surfaceContainerLow,
            border: state.hasPhoto ? null : Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// Tên dòng gõ tự do, gợi ý các tên đã dùng kèm số cây đang có (FR1.3).
class _CultivarField extends StatelessWidget {
  const _CultivarField({required this.initial, required this.plants});

  final String initial;
  final List<Plant> plants;

  /// "Đang có 2 cây", hoặc "Không còn nuôi · 1 cây" khi mọi cây dòng này đã chết/bán.
  String _countLabel(String name) {
    final key = foldText(name);
    final same = plants.where((p) => foldText(p.cultivarName) == key);
    final alive = same.where((p) => p.isAlive).length;
    return alive > 0 ? 'Đang có $alive cây' : 'Không còn nuôi · ${same.length} cây';
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    final names = [for (final p in plants) p.cultivarName];
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: initial),
      optionsBuilder: (v) => suggestCultivarNames(names, v.text),
      onSelected: cubit.cultivarNameChanged,
      optionsViewBuilder: (context, onSelected, options) => _Suggestions(
        options: options.toList(),
        onSelected: onSelected,
        countLabel: _countLabel,
      ),
      fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
        key: const Key('cultivar-field'),
        controller: controller,
        focusNode: focusNode,
        // Tên dòng là tên Latin/thương mại: tự sửa chính tả của iOS đổi
        // "clarinervium" thành "clarinet I'm" khi rời ô (đã gặp trên simulator).
        autocorrect: false,
        enableSuggestions: false,
        smartQuotesType: SmartQuotesType.disabled,
        smartDashesType: SmartDashesType.disabled,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Tên dòng',
          helperText: 'Theo cách người bán gọi',
          border: OutlineInputBorder(),
        ),
        onChanged: cubit.cultivarNameChanged,
        onSubmitted: (_) => onSubmit(),
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.options, required this.onSelected, required this.countLabel});

  final List<String> options;
  final AutocompleteOnSelected<String> onSelected;
  final String Function(String) countLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final query = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 2,
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: 232,
            maxWidth: MediaQuery.sizeOf(context).width - 32,
          ),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            shrinkWrap: true,
            children: [
              for (final (i, name) in options.indexed)
                ListTile(
                  key: Key('suggestion-$i'),
                  selected: i == query,
                  title: Text(name, style: text.bodyLarge),
                  subtitle: Text(countLabel(name)),
                  onTap: () => onSelected(name),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ngày mua bằng chip, như bảng ghi bù: hai ngày hay gặp, còn lại mở lịch.
class _PurchaseDateField extends StatelessWidget {
  const _PurchaseDateField({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    final today = dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final other = date != today && date != yesterday;
    return _ChipGroup(
      title: 'Ngày mua',
      chips: [
        ChoiceChip(
          key: const Key('date-today'),
          label: const Text('Hôm nay'),
          selected: date == today,
          onSelected: (_) => cubit.purchaseDateChanged(today),
        ),
        ChoiceChip(
          key: const Key('date-yesterday'),
          label: const Text('Hôm qua'),
          selected: date == yesterday,
          onSelected: (_) => cubit.purchaseDateChanged(yesterday),
        ),
        ChoiceChip(
          key: const Key('date-field'),
          avatar: other ? null : const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(other ? formatDate(date) : 'Chọn ngày…'),
          selected: other,
          onSelected: (_) async {
            final picked = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(2000),
              lastDate: today,
              helpText: 'Ngày mua',
            );
            if (picked != null) cubit.purchaseDateChanged(picked);
          },
        ),
      ],
    );
  }
}

/// Đặt cây vào một vùng ngay khi thêm, để lời khuyên mưa nắng đúng chỗ.
class _PlaceField extends StatelessWidget {
  const _PlaceField({required this.options, required this.selected});

  final List<PlaceOption> options;
  final PlaceOption? selected;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    // Không gian hoặc vùng vừa bị xoá: coi như "Để sau".
    final current = options.contains(selected) ? selected : null;
    return _ChipGroup(
      title: 'Đặt ở đâu',
      helper: 'Chọn vùng để lời khuyên mưa nắng đúng chỗ. Chỉnh vị trí chính xác sau trong Không gian.',
      chips: [
        for (final o in options)
          ChoiceChip(
            key: Key('place-${o.spaceId}-${o.zoneId ?? 'rest'}'),
            // Chấm màu nằm trong nhãn: ở chỗ avatar thì dấu tích khi chọn sẽ che mất nó.
            label: Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(radius: 5, backgroundColor: conditionColor(o.condition)),
              const SizedBox(width: 8),
              Flexible(child: Text(o.label, overflow: TextOverflow.ellipsis)),
            ]),
            selected: o == current,
            onSelected: (_) => cubit.placeChanged(o),
          ),
        ChoiceChip(
          key: const Key('place-later'),
          label: const Text('Để sau'),
          selected: current == null,
          onSelected: (_) => cubit.placeChanged(null),
        ),
      ],
    );
  }
}

class _ChipGroup extends StatelessWidget {
  const _ChipGroup({required this.title, required this.chips, this.helper});

  final String title;
  final List<Widget> chips;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
        if (helper != null) ...[
          const SizedBox(height: 8),
          Text(helper!, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ],
    );
  }
}

/// Mã ID cây sẽ nhận, để ghi lên thẻ chậu ngay khi mua.
class _CodeLine extends StatelessWidget {
  const _CodeLine({required this.text, required this.nextCode});

  /// Dòng có sẵn khi sửa; null khi thêm mới.
  final String? text;
  final String nextCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Row(children: [
      Icon(Icons.sell_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(width: 8),
      Expanded(
        child: text != null
            ? Text(text!, style: muted)
            : Text.rich(
                key: const Key('next-code'),
                TextSpan(children: [
                  const TextSpan(text: 'Mã sẽ là '),
                  TextSpan(
                    text: nextCode,
                    style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                  const TextSpan(text: ' · ghi lên thẻ chậu để dễ tìm'),
                ]),
                style: muted,
              ),
      ),
    ]);
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.state, required this.editing});

  final PlantFormState state;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    final theme = Theme.of(context);
    final noName = state.cultivarName.trim().isEmpty;
    final missing = switch ((state.hasPhoto, noName)) {
      (false, true) => 'Cần ảnh và tên dòng để lưu',
      (false, false) => 'Cần ảnh để lưu',
      (true, true) => 'Cần tên dòng để lưu',
      _ => null,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (missing != null && !state.processingPhoto) ...[
                Text(missing,
                    key: const Key('save-hint'),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
              ],
              FilledButton(
                key: const Key('save'),
                onPressed: state.canSave ? cubit.save : null,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: Text(state.saving ? 'Đang lưu…' : (editing ? 'Lưu thay đổi' : 'Lưu cây')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalFields extends StatefulWidget {
  const _OptionalFields({required this.initiallyExpanded});

  final bool initiallyExpanded;

  @override
  State<_OptionalFields> createState() => _OptionalFieldsState();
}

class _OptionalFieldsState extends State<_OptionalFields> {
  late final PlantFormState _initial = context.read<PlantFormCubit>().state;
  late final _seller = TextEditingController(text: _initial.seller);
  late final _price = TextEditingController(text: _initial.priceText);
  late final _scientific = TextEditingController(text: _initial.scientificName);
  late final _notes = TextEditingController(text: _initial.notes);

  @override
  void dispose() {
    for (final c in [_seller, _price, _scientific, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    InputDecoration deco(String label, {String? hint, String? suffix}) => InputDecoration(
        labelText: label, hintText: hint, suffixText: suffix, border: const OutlineInputBorder());
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: ExpansionTile(
        key: const Key('details'),
        title: const Text('Thêm chi tiết'),
        subtitle: const Text('Người bán, giá, tên khoa học, ghi chú'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        initiallyExpanded: widget.initiallyExpanded,
        childrenPadding: const EdgeInsets.only(top: 8),
        children: [
          TextField(
              controller: _seller,
              decoration: deco('Người bán'),
              autocorrect: false,
              onChanged: cubit.sellerChanged),
          const SizedBox(height: 16),
          TextField(
            controller: _price,
            decoration: deco('Giá mua', hint: 'Ví dụ 450000', suffix: 'đ'),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: cubit.priceChanged,
          ),
          const SizedBox(height: 16),
          TextField(
              controller: _scientific,
              decoration: deco('Tên khoa học'),
              autocorrect: false,
              enableSuggestions: false,
              smartQuotesType: SmartQuotesType.disabled,
              onChanged: cubit.scientificNameChanged),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            decoration: deco('Ghi chú'),
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            onChanged: cubit.notesChanged,
          ),
        ],
      ),
    );
  }
}
