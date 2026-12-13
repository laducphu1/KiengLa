import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/photos/photo_processing.dart';
import '../../domain/logic/dates.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/repositories/repositories.dart';
import '../common/plant_photo.dart';
import 'plant_form_cubit.dart';

/// Mở màn Thêm cây (S5) hoặc Sửa cây. Trả về mã cây khi đã lưu.
Future<String?> openPlantForm(BuildContext context, {Plant? existing}) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => BlocProvider(
          create: (_) => PlantFormCubit(
            repositories: context.read<Repositories>(),
            processor: context.read<PhotoProcessor>(),
            existing: existing,
          ),
          child: const PlantFormPage(),
        ),
      ),
    );

class PlantFormPage extends StatelessWidget {
  const PlantFormPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    return BlocConsumer<PlantFormCubit, PlantFormState>(
      listenWhen: (a, b) => a.savedCode != b.savedCode || a.error != b.error,
      listener: (context, state) {
        if (state.savedCode != null) {
          Navigator.of(context).pop(state.savedCode);
        } else if (state.error != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.error!)));
        }
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: Text(cubit.isEditing ? 'Sửa cây' : 'Thêm cây')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _PhotoField(state: state),
            const SizedBox(height: 20),
            _CultivarField(initial: state.cultivarName),
            const SizedBox(height: 12),
            _PurchaseDateField(date: state.purchaseDate),
            const SizedBox(height: 8),
            _OptionalFields(initiallyExpanded: cubit.isEditing),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: state.canSave ? cubit.save : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(state.saving ? 'Đang lưu…' : 'Lưu'),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({required this.state});

  final PlantFormState state;

  Future<void> _choose(BuildContext context) async {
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
    if (source == null || !context.mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Widget content;
    if (state.processingPhoto) {
      content = const Center(child: CircularProgressIndicator());
    } else if (state.newPhoto != null) {
      content = Image.memory(state.newPhoto!.main, fit: BoxFit.cover);
    } else if (state.existingPhotoPath != null) {
      content = PlantPhoto(photoPath: state.existingPhotoPath, size: PhotoSize.main);
    } else {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined, size: 36, color: scheme.primary),
          const SizedBox(height: 8),
          const Text('Chạm để chụp hoặc chọn ảnh'),
        ],
      );
    }
    return Semantics(
      button: true,
      label: state.hasPhoto ? 'Đổi ảnh' : 'Thêm ảnh',
      child: InkWell(
        key: const Key('photo-field'),
        borderRadius: BorderRadius.circular(12),
        onTap: state.processingPhoto ? null : () => _choose(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 240,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tên dòng gõ tự do, gợi ý các tên đã dùng (FR1.3).
class _CultivarField extends StatefulWidget {
  const _CultivarField({required this.initial});

  final String initial;

  @override
  State<_CultivarField> createState() => _CultivarFieldState();
}

class _CultivarFieldState extends State<_CultivarField> {
  // Tạo một lần: biểu mẫu dựng lại sau mỗi phím gõ, không được đăng ký lại.
  late final Stream<List<String>> _names = context
      .read<Repositories>()
      .plants
      .watchAll()
      .map((plants) => [for (final p in plants) p.cultivarName]);

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlantFormCubit>();
    return StreamBuilder<List<String>>(
      stream: _names,
      builder: (context, snap) {
        final names = snap.data ?? const <String>[];
        return Autocomplete<String>(
          initialValue: TextEditingValue(text: widget.initial),
          optionsBuilder: (v) => suggestCultivarNames(names, v.text),
          onSelected: cubit.cultivarNameChanged,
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
              hintText: 'Theo cách người bán gọi',
              border: OutlineInputBorder(),
            ),
            onChanged: cubit.cultivarNameChanged,
            onSubmitted: (_) => onSubmit(),
          ),
        );
      },
    );
  }
}

class _PurchaseDateField extends StatelessWidget {
  const _PurchaseDateField({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final label = date == today ? 'Hôm nay' : formatDate(date);
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Ngày mua',
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.zero,
      ),
      child: ListTile(
        key: const Key('date-field'),
        title: Text(label),
        trailing: const Icon(Icons.edit_calendar_outlined),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateTime(2000),
            lastDate: today,
            helpText: 'Ngày mua',
          );
          if (picked != null && context.mounted) {
            context.read<PlantFormCubit>().purchaseDateChanged(picked);
          }
        },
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
    InputDecoration deco(String label, [String? hint]) => InputDecoration(
        labelText: label, hintText: hint, border: const OutlineInputBorder());
    return ExpansionTile(
      title: const Text('Thêm chi tiết'),
      subtitle: const Text('Người bán, giá, tên khoa học, ghi chú'),
      tilePadding: EdgeInsets.zero,
      initiallyExpanded: widget.initiallyExpanded,
      childrenPadding: const EdgeInsets.only(top: 8),
      children: [
        TextField(
            controller: _seller,
            decoration: deco('Người bán'),
            autocorrect: false,
            onChanged: cubit.sellerChanged),
        const SizedBox(height: 12),
        TextField(
          controller: _price,
          decoration: deco('Giá mua (đồng)', 'Ví dụ 450000'),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: cubit.priceChanged,
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _scientific,
            decoration: deco('Tên khoa học'),
            autocorrect: false,
            enableSuggestions: false,
            smartQuotesType: SmartQuotesType.disabled,
            onChanged: cubit.scientificNameChanged),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          decoration: deco('Ghi chú'),
          minLines: 2,
          maxLines: 5,
          onChanged: cubit.notesChanged,
        ),
      ],
    );
  }
}
