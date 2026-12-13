import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/location_resolver.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../common/plant_photo.dart';
import '../plant_form/plant_form_page.dart';
import '../shell/nav_cubit.dart';
import '../spaces/space_dialogs.dart';
import 'care_section.dart';

/// Mở S3. Nhớ NavCubit của nơi mở (nếu có) để nút vị trí chuyển được sang tab
/// Không gian; trang mới nằm ngoài cây widget của khung tab.
Future<void> openPlantDetail(BuildContext context, String plantId) {
  final nav = context.read<NavCubit?>();
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PlantDetailPage(plantId: plantId, nav: nav),
  ));
}

enum _Action { markAlive, markDead, markGivenAway, delete }

const _heroHeight = 320.0;

/// S3 Hồ sơ cây: ảnh lớn, tên, chỗ đặt, chăm sóc, nhật ký, thông tin.
class PlantDetailPage extends StatefulWidget {
  const PlantDetailPage({super.key, required this.plantId, this.nav});

  final String plantId;
  final NavCubit? nav;

  @override
  State<PlantDetailPage> createState() => _PlantDetailPageState();
}

class _PlantDetailPageState extends State<PlantDetailPage> {
  // Đăng ký một lần; trang có thể dựng lại nhiều lần (ví dụ bàn phím ở trang trên).
  late final Stream<Plant?> _plant =
      context.read<Repositories>().plants.watchAll().map((all) {
    for (final p in all) {
      if (p.id == widget.plantId) return p;
    }
    return null;
  });

  late final Stream<List<Space>> _spaces = context.read<Repositories>().spaces.watchAll();
  late final Stream<List<Shelf>> _shelves = context.read<Repositories>().shelves.watchAll();

  final _scroll = ScrollController();
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final collapsed = _scroll.offset > _heroHeight - kToolbarHeight - 24;
      if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Space>>(
      stream: _spaces,
      builder: (context, spacesSnap) => StreamBuilder<List<Shelf>>(
        stream: _shelves,
        builder: (context, shelvesSnap) => _build(
          context,
          spacesSnap.data ?? const [],
          shelvesSnap.data ?? const [],
        ),
      ),
    );
  }

  Widget _build(BuildContext context, List<Space> spaces, List<Shelf> shelves) {
    return StreamBuilder<Plant?>(
      stream: _plant,
      builder: (context, snap) {
        final plant = snap.data;
        if (plant == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('Cây này không còn trong bộ sưu tập.'),
            ),
          );
        }
        final loc = LocationResolver(spaces: spaces, shelves: shelves).resolve(plant);
        return Scaffold(
          body: CustomScrollView(
            controller: _scroll,
            slivers: [
              _hero(context, plant),
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Title(
                      plant: plant,
                      location: describePlacement(plant, spaces, shelves),
                      condition: loc?.condition,
                      onOpenSpace: widget.nav == null ? null : () => _openSpace(context),
                    ),
                    if (!plant.isAlive)
                      _StatusCard(
                        plant: plant,
                        onRestore: () => _onAction(context, plant, _Action.markAlive),
                      ),
                    CareSection(plant: plant),
                    _Info(plant: plant),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _hero(BuildContext context, Plant plant) {
    final scheme = Theme.of(context).colorScheme;
    // Nút tròn nền sáng để đọc được trên mọi ảnh; khi thu gọn thì như nút thường.
    final round = IconButton.styleFrom(
      backgroundColor: _collapsed ? Colors.transparent : scheme.surface.withValues(alpha: 0.85),
      foregroundColor: scheme.onSurface,
    );
    Widget photo = PlantPhoto(photoPath: plant.photoPath, size: PhotoSize.main);
    if (!plant.isAlive) {
      photo = Opacity(
        opacity: 0.55,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: photo,
        ),
      );
    }
    return SliverAppBar(
      pinned: true,
      expandedHeight: _heroHeight,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Center(child: BackButton(style: round)),
      ),
      title: _collapsed
          ? Text(plant.cultivarName, maxLines: 1, overflow: TextOverflow.ellipsis)
          : null,
      actions: [
        IconButton(
          tooltip: 'Sửa hồ sơ',
          style: round,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => openPlantForm(context, existing: plant),
        ),
        const SizedBox(width: 4),
        PopupMenuButton<_Action>(
          key: const Key('plant-menu'),
          tooltip: 'Thêm thao tác',
          style: round,
          onSelected: (a) => _onAction(context, plant, a),
          itemBuilder: (_) => [
            if (!plant.isAlive)
              const PopupMenuItem(value: _Action.markAlive, child: Text('Đánh dấu đang nuôi')),
            if (plant.status != PlantStatus.dead)
              const PopupMenuItem(value: _Action.markDead, child: Text('Đánh dấu đã chết')),
            if (plant.status != PlantStatus.givenAway)
              const PopupMenuItem(value: _Action.markGivenAway, child: Text('Đánh dấu đã bán/tặng')),
            const PopupMenuItem(value: _Action.delete, child: Text('Xoá hồ sơ cây')),
          ],
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: ColoredBox(color: scheme.surfaceContainerHighest, child: photo),
      ),
    );
  }

  void _openSpace(BuildContext context) {
    widget.nav?.select(AppTab.spaces);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _onAction(BuildContext context, Plant plant, _Action action) async {
    final repos = context.read<Repositories>();
    switch (action) {
      case _Action.markAlive:
        await repos.plants.save(plant.copyWith(status: PlantStatus.alive));
      case _Action.markDead:
        await repos.plants.save(plant.copyWith(status: PlantStatus.dead));
      case _Action.markGivenAway:
        await repos.plants.save(plant.copyWith(status: PlantStatus.givenAway));
      case _Action.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Xoá ${plant.cultivarName}?'),
            content: const Text(
                'Hồ sơ và ảnh của cây sẽ bị xoá vĩnh viễn, không khôi phục được. '
                'Nếu cây đã chết hoặc đã bán, hãy đánh dấu thay vì xoá để giữ lịch sử.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xoá')),
            ],
          ),
        );
        if (ok != true || !context.mounted) return;
        final photo = plant.photoPath;
        Navigator.of(context).pop();
        await repos.plants.delete(plant.id);
        if (photo != null) await repos.photos.deletePhoto(photo);
    }
  }
}

/// Tên dòng, dòng phụ (mã · tháng mua · đã nuôi) và nút chỗ đặt.
class _Title extends StatelessWidget {
  const _Title({
    required this.plant,
    required this.location,
    required this.condition,
    required this.onOpenSpace,
  });

  final Plant plant;
  final String location;
  final ZoneCondition? condition;
  final VoidCallback? onOpenSpace;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final owned = formatOwned(plant.purchaseDate, DateTime.now());
    final meta = [
      plant.code,
      'Mua ${formatMonthYear(plant.purchaseDate)}',
      // Chưa lưu ngày chết/bán nên không tính được đã nuôi bao lâu.
      if (plant.isAlive) owned[0].toLowerCase() + owned.substring(1),
    ].join(' · ');
    final unplaced = plant.placement is Unplaced;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            plant.cultivarName,
            style: text.headlineSmall?.copyWith(fontSize: 24, height: 32 / 24, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(meta, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          if (plant.isAlive) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('plant-location'),
              onPressed: onOpenSpace,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.only(left: 12, right: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                side: BorderSide(color: scheme.outlineVariant),
                foregroundColor: unplaced ? scheme.primary : scheme.onSurface,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (condition != null)
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: conditionColor(condition!), shape: BoxShape.circle),
                  )
                else
                  const Icon(Icons.map_outlined, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    unplaced ? 'Chưa đặt chỗ · đặt trong Không gian' : location,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onOpenSpace != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant),
                ],
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cây đã chết hoặc đã bán/tặng: nói rõ trạng thái và cho đổi lại ngay.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.plant, required this.onRestore});

  final Plant plant;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final dead = plant.status == PlantStatus.dead;
    return Container(
      key: const Key('plant-status'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.inverseSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(dead ? 'Đã chết' : 'Đã bán/tặng',
                style: text.labelSmall?.copyWith(color: scheme.onInverseSurface)),
          ),
          const SizedBox(height: 8),
          Text(
            dead
                ? 'Hồ sơ giữ lại để xem nhật ký và rút kinh nghiệm. '
                    'Cây không còn nhận việc và không có trong bản tin.'
                : 'Hồ sơ giữ lại để tra cứu. Cây không còn nhận việc và không có trong bản tin.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('mark-alive'),
            onPressed: onRestore,
            icon: const Icon(Icons.restore, size: 18),
            label: const Text('Đánh dấu đang nuôi'),
          ),
        ],
      ),
    );
  }
}

/// Thông tin ít khi cần, để cuối trang.
class _Info extends StatelessWidget {
  const _Info({required this.plant});

  final Plant plant;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final rows = <(String, String)>[
      ('Ngày mua', formatDate(plant.purchaseDate)),
      if (plant.seller != null) ('Người bán', plant.seller!),
      if (plant.priceVnd != null) ('Giá mua', formatVnd(plant.priceVnd!)),
      if (plant.scientificName != null) ('Tên khoa học', plant.scientificName!),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Thông tin', style: text.titleMedium),
          const SizedBox(height: 4),
          for (final (label, value) in rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: scheme.outlineVariant))),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: SelectableText(value, style: text.bodyMedium)),
                ],
              ),
            ),
          if (plant.notes != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(plant.notes!, style: text.bodyMedium),
            ),
        ],
      ),
    );
  }
}
