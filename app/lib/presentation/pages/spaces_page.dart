import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/location_resolver.dart';
import '../../domain/models/care.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../plant_detail/plant_detail_page.dart';
import '../spaces/shelf_page.dart';
import '../care/care_cubit.dart';
import '../care/care_widgets.dart';
import '../spaces/space_dialogs.dart';
import '../spaces/space_map.dart';
import '../spaces/spaces_cubit.dart';

/// S4 Không gian: sơ đồ 2D, vùng điều kiện, kệ nhiều tầng, khay "Chưa đặt".
class SpacesPage extends StatelessWidget {
  const SpacesPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => SpacesCubit(context.read<Repositories>()),
        child: const _SpacesView(),
      );
}

Future<void> _newSpace(BuildContext context) async {
  final cubit = context.read<SpacesCubit>();
  final r = await showSpaceForm(context);
  if (r != null) {
    await cubit.createSpace(name: r.name, shape: r.shape, defaultCondition: r.defaultCondition);
  }
}

/// Cây đang nuôi nằm trong [space] (trên sơ đồ hoặc trên kệ), kèm điều kiện.
Map<String, ZoneCondition> _conditionsIn(SpacesState state, Space space) {
  final resolver = LocationResolver(spaces: state.spaces, shelves: state.shelves);
  return {
    for (final p in state.plants)
      if (p.isAlive)
        if (resolver.resolve(p) case final loc? when loc.space.id == space.id) p.id: loc.condition,
  };
}

class _SpacesView extends StatelessWidget {
  const _SpacesView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SpacesCubit>().state;
    final overdueIds = context.select<CareCubit, Set<String>>((c) => c.state.overview.overduePlantIds);
    final space = state.selected;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    String summary = '';
    if (state.loaded) {
      if (space == null) {
        summary = 'Chưa có không gian nào';
      } else {
        final ids = _conditionsIn(state, space).keys;
        final overdue = ids.where(overdueIds.contains).length;
        summary = [
          space.name,
          '${ids.length} cây',
          if (state.shelvesInSelected.isNotEmpty) '${state.shelvesInSelected.length} kệ',
          if (overdue > 0) '$overdue quá hạn bón',
        ].join(' · ');
      }
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        centerTitle: false,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Không gian', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
            if (summary.isNotEmpty)
              Text(summary,
                  key: const Key('space-summary'),
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
        actions: [if (space != null) _SpaceMenu(space: space)],
      ),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : space == null
              ? const _NoSpace()
              : _SpaceBody(state: state, space: space),
    );
  }
}

/// Hàng chip chọn không gian, chip cuối để thêm không gian mới.
class _SpaceChips extends StatelessWidget {
  const _SpaceChips({required this.state});

  final SpacesState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpacesCubit>();
    return SingleChildScrollView(
      key: const Key('space-chips'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
      child: Row(children: [
        for (final s in state.spaces)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              key: Key('space-chip-${s.id}'),
              label: Text(s.name),
              selected: s.id == state.selected?.id,
              onSelected: (_) => cubit.select(s.id),
            ),
          ),
        ActionChip(
          key: const Key('add-space'),
          avatar: const Icon(Icons.add),
          label: const Text('Thêm'),
          onPressed: () => _newSpace(context),
        ),
      ]),
    );
  }
}

enum _SpaceAction { edit, delete }

class _SpaceMenu extends StatelessWidget {
  const _SpaceMenu({required this.space});

  final Space space;

  @override
  Widget build(BuildContext context) => PopupMenuButton<_SpaceAction>(
        key: const Key('space-menu'),
        tooltip: 'Sửa hoặc xoá không gian',
        onSelected: (a) async {
          final cubit = context.read<SpacesCubit>();
          switch (a) {
            case _SpaceAction.edit:
              final r = await showSpaceForm(context, existing: space);
              if (r != null) {
                await cubit.updateSpace(
                    space.copyWith(name: r.name, shape: r.shape, defaultCondition: r.defaultCondition));
              }
            case _SpaceAction.delete:
              final ok = await confirmDelete(context,
                  title: 'Xoá ${space.name}?',
                  message: 'Vùng và kệ của không gian này bị xoá. Cây trong đó về khay "Chưa đặt", hồ sơ cây vẫn giữ nguyên.');
              if (ok) await cubit.deleteSpace(space.id);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: _SpaceAction.edit, child: Text('Sửa tên, hình dạng')),
          PopupMenuItem(value: _SpaceAction.delete, child: Text('Xoá không gian')),
        ],
      );
}

class _NoSpace extends StatelessWidget {
  const _NoSpace();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    Widget step(int n, String label) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: scheme.secondaryContainer,
              foregroundColor: scheme.onSecondaryContainer,
              child: Text('$n', style: text.labelLarge),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(label, style: text.bodyMedium),
              ),
            ),
          ]),
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(children: [
        const _MiniMap(),
        const SizedBox(height: 24),
        Text('Vẽ chỗ để cây của bạn', style: text.titleMedium),
        const SizedBox(height: 8),
        Text('Lời khuyên mưa, nắng trên Hôm nay dựa vào chỗ đặt của từng cây.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 20),
        step(1, 'Tạo một không gian, như Ban công hay Sân thượng'),
        step(2, 'Vẽ phần có mái che, phần hứng mưa'),
        step(3, 'Kéo cây và kệ vào đúng chỗ'),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => _newSpace(context),
          icon: const Icon(Icons.add),
          label: const Text('Tạo không gian'),
        ),
      ]),
    );
  }
}

/// Hình minh hoạ: một sơ đồ nhỏ có phần mái che và phần hứng mưa.
class _MiniMap extends StatelessWidget {
  const _MiniMap();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Color tint(ZoneCondition c, double a) =>
        Color.alphaBlend(conditionColor(c).withValues(alpha: a), scheme.surface);
    Widget pot(double x, double y, Color c) => Positioned(
          left: x,
          top: y,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.surface, width: 2),
              boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
            ),
            child: Icon(Icons.eco_outlined, size: 18, color: scheme.onPrimaryContainer),
          ),
        );
    return ExcludeSemantics(
      child: Container(
        width: 232,
        height: 150,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tint(ZoneCondition.rainExposed, 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outline),
        ),
        child: Stack(children: [
          Container(
            width: 120,
            decoration: BoxDecoration(
              color: tint(ZoneCondition.covered, 0.35),
              border: Border(right: BorderSide(color: conditionColor(ZoneCondition.covered), width: 1.5)),
            ),
          ),
          pot(28, 30, scheme.primaryContainer),
          pot(66, 88, scheme.secondaryContainer),
          pot(160, 52, scheme.tertiaryContainer),
        ]),
      ),
    );
  }
}

class _SpaceBody extends StatefulWidget {
  const _SpaceBody({required this.state, required this.space});

  final SpacesState state;
  final Space space;

  @override
  State<_SpaceBody> createState() => _SpaceBodyState();
}

class _SpaceBodyState extends State<_SpaceBody> {
  /// Kệ đang nằm dưới cây được kéo, để báo trước cây sẽ đặt vào đâu.
  Shelf? _hoverShelf;

  Future<void> _openZone(Zone zone) async {
    final cubit = context.read<SpacesCubit>();
    final care = context.read<CareCubit>();
    final overview = care.state.overview;
    final plantIds = overview.alivePlantIdsInZone(zone.id);
    final zoneDays = overview.zoneInterval(zone.id);
    final choice = await showZoneSheet(context,
        title: zone.name,
        current: zone.condition,
        allowDelete: true,
        plantCount: plantIds.length,
        intervalLabel: zoneDays == null ? 'Mặc định (${overview.defaultFertilizeDays} ngày)' : 'Mỗi $zoneDays ngày');
    if (!mounted) return;
    switch (choice) {
      case PickCondition(:final condition):
        await cubit.changeZone(zone.id, condition);
      case DeleteZone():
        await cubit.deleteZone(zone.id);
        await care.setFertilizeInterval(ZoneTarget(zone.id), null);
      case FertilizeZone():
        await quickFertilize(context, plantIds, who: '${plantIds.length} cây ở ${zone.name}');
      case EditZoneInterval():
        final picked = await showIntervalDialog(context,
            title: 'Chu kỳ bón phân của ${zone.name}',
            current: zoneDays,
            inheritedLabel: 'Mặc định (${overview.defaultFertilizeDays} ngày)');
        if (picked != null) await care.setFertilizeInterval(ZoneTarget(zone.id), picked.days);
      case null:
    }
  }

  /// Chạm một mục chú giải: có đúng một vùng loại đó thì mở vùng, còn lại thì
  /// chuyển sang Vẽ vùng.
  void _tapCondition(ZoneCondition c) {
    final zones = [for (final z in widget.space.zones) if (z.condition == c) z];
    if (zones.length == 1) {
      _openZone(zones.single);
    } else {
      context.read<SpacesCubit>().setMode(MapMode.zones);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final space = widget.space;
    final cubit = context.read<SpacesCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Stack(children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SpaceChips(state: state),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SegmentedButton<MapMode>(
              segments: const [
                ButtonSegment(value: MapMode.arrange, icon: Icon(Icons.open_with), label: Text('Sắp xếp cây')),
                ButtonSegment(value: MapMode.zones, icon: Icon(Icons.crop_square), label: Text('Vẽ vùng')),
              ],
              selected: {state.mode},
              onSelectionChanged: (v) => cubit.setMode(v.single),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              state.mode == MapMode.zones
                  ? 'Kéo trên sơ đồ để vẽ một vùng. Chạm vào vùng để đổi loại hoặc xoá.'
                  : 'Giữ và kéo cây từ khay lên sơ đồ, hoặc thả vào kệ.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SpaceMap(
                      space: space,
                      shelves: state.shelvesInSelected,
                      plants: state.plantsOnSelectedMap,
                      mode: state.mode,
                      shelfPlantCount: state.plantCountOnShelf,
                      onDropPlant: cubit.dropOnMap,
                      onShelfHover: (k) => setState(() => _hoverShelf = k),
                      onDropOnShelf: (plantId, shelf) async {
                        setState(() => _hoverShelf = null);
                        await cubit.dropOnShelf(plantId, shelf.id, shelf.tierCount - 1);
                        messenger.showSnackBar(SnackBar(
                            content: Text('Đã đặt lên tầng trên cùng của ${shelf.name}. Chạm vào kệ để đổi tầng.')));
                      },
                      onMoveShelf: cubit.moveShelf,
                      onDrawZone: (rect) async {
                        final choice = await showZoneSheet(context, title: 'Vùng này là');
                        if (choice is PickCondition) await cubit.addZone(rect, choice.condition);
                      },
                      onTapZone: _openZone,
                      onTapShelf: (k) => openShelfPage(context, k.id),
                      onTapPlant: (p) => openPlantDetail(context, p.id),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ZoneSummary(
                    space: space,
                    conditions: _conditionsIn(state, space),
                    onTap: _tapCondition,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (state.mode == MapMode.arrange) _Tray(plants: state.unplaced),
        ],
      ),
      if (_hoverShelf case final k?)
        Positioned(
          left: 16,
          right: 16,
          bottom: state.mode == MapMode.arrange ? 140 : 16,
          child: IgnorePointer(
            child: Container(
              key: const Key('shelf-drop-hint'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Thả để đặt lên tầng trên cùng của ${k.name}',
                  style: text.bodyMedium?.copyWith(color: scheme.onInverseSurface)),
            ),
          ),
        ),
    ]);
  }
}

/// Chú giải kèm số cây theo từng loại vùng; chạm để mở vùng.
class _ZoneSummary extends StatelessWidget {
  const _ZoneSummary({required this.space, required this.conditions, required this.onTap});

  final Space space;
  final Map<String, ZoneCondition> conditions;
  final void Function(ZoneCondition) onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget item(ZoneCondition c) {
      final present = c == space.defaultCondition || space.zones.any((z) => z.condition == c);
      final n = conditions.values.where((v) => v == c).length;
      final color = conditionColor(c);
      return Expanded(
        child: OutlinedButton(
          key: Key('legend-${c.name}'),
          onPressed: () => onTap(c),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            foregroundColor: scheme.onSurface,
            side: BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Row(children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: Color.alphaBlend(color.withValues(alpha: 0.5), scheme.surface),
                border: Border.all(color: color, width: 1.5),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(conditionLabel(c), maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelMedium),
                  Text(present ? '$n cây' : 'chưa vẽ',
                      maxLines: 1,
                      style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ]),
        ),
      );
    }

    return Row(children: [
      for (final (i, c) in ZoneCondition.values.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        item(c),
      ],
    ]);
  }
}

/// Khay "Chưa đặt": nguồn để kéo cây lên sơ đồ, và nơi thả cây để bỏ vị trí.
class _Tray extends StatelessWidget {
  const _Tray({required this.plants});

  final List<Plant> plants;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpacesCubit>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return DragTarget<PlantDrag>(
      onAcceptWithDetails: (d) => cubit.unplacePlant(d.data.plantId),
      builder: (context, candidates, _) => Container(
        key: const Key('tray'),
        width: double.infinity,
        decoration: BoxDecoration(
          color: candidates.isEmpty ? scheme.surfaceContainerLow : scheme.primaryContainer,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Expanded(child: Text('Chưa đặt · ${plants.length} cây', style: text.titleSmall)),
              TextButton.icon(
                key: const Key('add-shelf'),
                onPressed: () async {
                  final r = await showShelfForm(context);
                  if (r != null) await cubit.addShelf(name: r.name, tierCount: r.tierCount);
                },
                icon: const Icon(Icons.shelves),
                label: const Text('Thêm kệ'),
              ),
            ]),
            SizedBox(
              height: potSize + 22,
              child: plants.isEmpty
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        candidates.isEmpty ? 'Mọi cây đều đã có chỗ.' : 'Thả vào đây để bỏ vị trí của cây.',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: plants.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) => SizedBox(
                        width: 68,
                        child: Column(children: [
                          DraggablePot(key: Key('tray-${plants[i].id}'), plant: plants[i]),
                          const SizedBox(height: 4),
                          Text(plants[i].cultivarName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: text.labelSmall),
                        ]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
