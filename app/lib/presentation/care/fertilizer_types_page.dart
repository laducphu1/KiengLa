import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/text.dart';
import 'care_cubit.dart';
import 'care_widgets.dart';

Future<void> openFertilizerTypes(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const FertilizerTypesPage()));

/// Loại phân do người dùng tự tạo (FR3.4): thêm, đổi tên, xoá.
class FertilizerTypesPage extends StatelessWidget {
  const FertilizerTypesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<CareCubit>();
    final types = cubit.state.fertilizerTypes.toList()
      ..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
    final last = cubit.state.overview.lastFertilizer;
    return Scaffold(
      appBar: AppBar(title: const Text('Loại phân bón')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-fertilizer-type'),
        onPressed: () async {
          final name = await showNameDialog(context, title: 'Loại phân mới', hint: 'NPK 20-20-20, phân trùn quế');
          if (name != null) await cubit.addFertilizerType(name);
        },
        icon: const Icon(Icons.add),
        label: const Text('Thêm loại phân'),
      ),
      body: types.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Chưa có loại phân nào. Khi bón, giữ nút Xong để chọn hoặc tạo loại phân; '
                  'lần sau ứng dụng tự dùng loại vừa chọn.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final t in types)
                  ListTile(
                    key: Key('fertilizer-${t.id}'),
                    title: Text(t.name),
                    subtitle: t.id == last?.id ? const Text('Đang dùng mặc định') : null,
                    onTap: () async {
                      final name = await showNameDialog(context, title: 'Đổi tên', initial: t.name);
                      if (name != null) await cubit.renameFertilizerType(t, name);
                    },
                    trailing: IconButton(
                      tooltip: 'Xoá',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text('Xoá ${t.name}?'),
                            content: const Text(
                                'Các lần bón đã ghi vẫn giữ, nhưng sẽ hiện là "loại phân đã xoá".'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: const Text('Huỷ')),
                              FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Xoá')),
                            ],
                          ),
                        );
                        if (ok == true) await cubit.deleteFertilizerType(t.id);
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
