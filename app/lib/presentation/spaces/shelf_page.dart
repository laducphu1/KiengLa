import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/location_resolver.dart';
import '../../domain/logic/placement.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../plant_detail/plant_detail_page.dart';
import 'space_dialogs.dart';
import 'space_map.dart';
import 'spaces_cubit.dart';

Future<void> openShelfPage(BuildContext context, String shelfId) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BlocProvider.value(
        value: context.read<SpacesCubit>(),
        child: ShelfPage(shelfId: shelfId),
      ),
    ));

/// Kệ nhìn từ phía trước: tầng trên cùng ở trên. Mọi tầng thừa kế vùng tại vị
/// trí của kệ (K7).
class ShelfPage extends StatelessWidget {
  const ShelfPage({super.key, required this.shelfId});

  final String shelfId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SpacesCubit>().state;
    final shelf = state.shelves.where((k) => k.id == shelfId).firstOrNull;
    if (shelf == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Kệ này đã bị xoá.')));
    }
    final space = state.spaces.where((s) => s.id == shelf.spaceId).firstOrNull;
    final zone = space == null ? null : LocationResolver.zoneAt(space, shelf.position);
    final condition = zone?.condition ?? space?.defaultCondition;
    final cubit = context.read<SpacesCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(shelf.name),
        actions: [
          IconButton(
            tooltip: 'Sửa kệ',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final r = await showShelfForm(context, name: shelf.name, tierCount: shelf.tierCount);
              if (r != null) await cubit.updateShelf(shelf.id, name: r.name, tierCount: r.tierCount);
            },
          ),
          IconButton(
            tooltip: 'Xoá kệ',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirmDelete(context,
                  title: 'Xoá ${shelf.name}?',
                  message: 'Cây trên kệ về khay "Chưa đặt", hồ sơ cây vẫn giữ nguyên.');
              if (!ok || !context.mounted) return;
              Navigator.of(context).pop();
              await cubit.deleteShelf(shelf.id);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (condition != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                CircleAvatar(radius: 6, backgroundColor: conditionColor(condition)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Vùng ${conditionLabel(condition)}${space == null ? '' : ' · ${space.name}'}. '
                      'Muốn đổi vùng thì kéo kệ sang chỗ khác trên sơ đồ.'),
                ),
              ]),
            ),
          for (var t = shelf.tierCount - 1; t >= 0; t--)
            _TierRow(
              shelf: shelf,
              tier: t,
              plants: [for (final p in plantsOnTier(state.plants, shelf.id, t)) if (p.isAlive) p],
            ),
        ],
      ),
      bottomNavigationBar: const _RemoveFromShelfTarget(),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({required this.shelf, required this.tier, required this.plants});

  final Shelf shelf;
  final int tier;
  final List<Plant> plants;

  String get _title {
    final n = tier + 1;
    if (shelf.tierCount == 1) return 'Tầng 1';
    if (tier == shelf.tierCount - 1) return 'Tầng $n (trên cùng)';
    if (tier == 0) return 'Tầng $n (dưới cùng)';
    return 'Tầng $n';
  }

  Future<void> _addFromTray(BuildContext context) async {
    final cubit = context.read<SpacesCubit>();
    final candidates = cubit.state.unplaced;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: candidates.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Không có cây nào trong khay "Chưa đặt". '
                    'Cây đã có chỗ thì kéo trên sơ đồ hoặc giữa các tầng.'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final p in candidates)
                    ListTile(
                      leading: PotToken(plant: p, size: 40),
                      title: Text(p.cultivarName),
                      subtitle: Text(p.code),
                      onTap: () => Navigator.pop(context, p.id),
                    ),
                ],
              ),
      ),
    );
    if (picked != null) await cubit.dropOnShelf(picked, shelf.id, tier);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpacesCubit>();
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<PlantDrag>(
      onAcceptWithDetails: (d) => cubit.dropOnShelf(d.data.plantId, shelf.id, tier),
      builder: (context, candidates, _) => Container(
        key: Key('tier-$tier'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: candidates.isEmpty ? scheme.surfaceContainerLow : scheme.primaryContainer,
          borderRadius: BorderRadius.circular(8),
          // Thanh gỗ dưới mỗi tầng cho giống kệ thật.
          border: Border(bottom: BorderSide(color: scheme.outline, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text(_title, style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              Text('${plants.length} cây', style: Theme.of(context).textTheme.bodySmall),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < plants.length; i++)
                  _ShelfPlantTile(plant: plants[i], shelf: shelf, tier: tier, index: i),
                _AddTile(key: Key('add-to-tier-$tier'), onTap: () => _addFromTray(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Giữ để kéo (để không lẫn với cuộn trang). Thả lên một cây khác thì chèn
/// vào trước cây đó.
class _ShelfPlantTile extends StatelessWidget {
  const _ShelfPlantTile({
    required this.plant,
    required this.shelf,
    required this.tier,
    required this.index,
  });

  final Plant plant;
  final Shelf shelf;
  final int tier;
  final int index;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpacesCubit>();
    Widget tile() => SizedBox(
          width: 72,
          child: Column(children: [
            PotToken(plant: plant, size: 56),
            const SizedBox(height: 4),
            Text(plant.cultivarName,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall),
          ]),
        );
    return DragTarget<PlantDrag>(
      onWillAcceptWithDetails: (d) => d.data.plantId != plant.id,
      onAcceptWithDetails: (d) =>
          cubit.dropOnShelf(d.data.plantId, shelf.id, tier, index: index),
      builder: (context, candidates, _) => LongPressDraggable<PlantDrag>(
        data: PlantDrag(plant.id),
        feedback: Material(type: MaterialType.transparency, child: tile()),
        childWhenDragging: Opacity(opacity: 0.3, child: tile()),
        child: GestureDetector(
          key: Key('shelf-plant-${plant.id}'),
          onTap: () => openPlantDetail(context, plant.id),
          child: Container(
            decoration: candidates.isEmpty
                ? null
                : BoxDecoration(
                    border: Border(
                        left: BorderSide(color: Theme.of(context).colorScheme.primary, width: 3))),
            child: tile(),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: SizedBox(
          width: 72,
          child: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).colorScheme.outline),
              ),
              child: const Icon(Icons.add),
            ),
            const SizedBox(height: 4),
            Text('Thêm cây', style: Theme.of(context).textTheme.labelSmall),
          ]),
        ),
      );
}

class _RemoveFromShelfTarget extends StatelessWidget {
  const _RemoveFromShelfTarget();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpacesCubit>();
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: DragTarget<PlantDrag>(
        onAcceptWithDetails: (d) => cubit.unplacePlant(d.data.plantId),
        builder: (context, candidates, _) => Container(
          key: const Key('remove-from-shelf'),
          height: 56,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: candidates.isEmpty ? scheme.surfaceContainerLow : scheme.errorContainer,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: const Text('Giữ và kéo cây vào đây để bỏ khỏi kệ'),
        ),
      ),
    );
  }
}
