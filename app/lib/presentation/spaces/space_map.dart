import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../../domain/logic/location_resolver.dart';
import '../../domain/logic/placement.dart';
import '../../domain/models/geometry.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../care/care_cubit.dart';
import '../care/care_widgets.dart';
import '../common/plant_photo.dart';
import 'space_dialogs.dart';
import 'spaces_cubit.dart';

/// Dữ liệu kéo: một cây, hoặc một kệ.
class PlantDrag {
  const PlantDrag(this.plantId);

  final String plantId;
}

class ShelfDrag {
  const ShelfDrag(this.shelfId);

  final String shelfId;
}

const potSize = 44.0;
const shelfSize = Size(96, 58);

/// Ảnh tròn của một chậu.
class PotToken extends StatelessWidget {
  const PotToken({super.key, required this.plant, this.size = potSize});

  final Plant plant;
  final double size;

  @override
  Widget build(BuildContext context) {
    final overdue = context.select<CareCubit, bool>(
        (c) => c.state.overview.overduePlantIds.contains(plant.id));
    final pot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
      ),
      child: ClipOval(child: PlantPhoto(photoPath: plant.photoPath)),
    );
    if (!overdue) return pot;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        pot,
        Positioned(
          right: -2,
          top: -2,
          child: OverdueDot(key: Key('overdue-${plant.id}'), size: size * 0.32),
        ),
      ]),
    );
  }
}

/// Chậu kéo được. Dùng điểm chạm làm mốc: toạ độ khi thả chính là vị trí ngón
/// tay, còn hình đang kéo được dời lên để nằm giữa ngón tay.
class DraggablePot extends StatelessWidget {
  const DraggablePot({super.key, required this.plant, this.onTap});

  final Plant plant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Draggable<PlantDrag>(
        data: PlantDrag(plant.id),
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: Transform.translate(
          offset: const Offset(-potSize / 2, -potSize / 2),
          child: Material(
            type: MaterialType.transparency,
            child: PotToken(plant: plant, size: potSize * 1.15),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: PotToken(plant: plant)),
        child: Semantics(
          button: true,
          label: plant.cultivarName,
          child: GestureDetector(onTap: onTap, child: PotToken(plant: plant)),
        ),
      );
}

class SpaceMap extends StatefulWidget {
  const SpaceMap({
    super.key,
    required this.space,
    required this.shelves,
    required this.plants,
    required this.mode,
    required this.shelfPlantCount,
    required this.onDropPlant,
    required this.onDropOnShelf,
    required this.onMoveShelf,
    required this.onDrawZone,
    required this.onTapZone,
    required this.onTapShelf,
    required this.onTapPlant,
    this.onShelfHover,
  });

  final Space space;
  final List<Shelf> shelves;

  /// Cây nằm trực tiếp trên sơ đồ của không gian này.
  final List<Plant> plants;
  final MapMode mode;
  final int Function(String shelfId) shelfPlantCount;
  final void Function(String plantId, NormalizedPoint at) onDropPlant;
  final void Function(String plantId, Shelf shelf) onDropOnShelf;
  final void Function(String shelfId, NormalizedPoint to) onMoveShelf;
  final void Function(NormalizedRect rect) onDrawZone;
  final void Function(Zone zone) onTapZone;
  final void Function(Shelf shelf) onTapShelf;
  final void Function(Plant plant) onTapPlant;

  /// Kệ đang nằm dưới cây được kéo (null khi kéo ra khỏi kệ).
  final void Function(Shelf? shelf)? onShelfHover;

  @override
  State<SpaceMap> createState() => _SpaceMapState();
}

class _SpaceMapState extends State<SpaceMap> {
  final _boxKey = GlobalKey();
  NormalizedPoint? _drawStart;
  NormalizedPoint? _drawNow;

  NormalizedPoint _toNormalized(Offset local, Size size) =>
      clampedPoint(local.dx / size.width, local.dy / size.height);

  NormalizedPoint? _globalToNormalized(Offset global) {
    final box = _boxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    return _toNormalized(box.globalToLocal(global), box.size);
  }

  Rect _rectOf(NormalizedRect r, Size s) =>
      Rect.fromLTWH(r.left * s.width, r.top * s.height, r.width * s.width, r.height * s.height);

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: widget.space.shape.aspectRatio,
        child: LayoutBuilder(builder: (context, constraints) {
          final size = constraints.biggest;
          final map = Stack(
            key: _boxKey,
            clipBehavior: Clip.hardEdge,
            children: [
              _base(),
              for (final z in widget.space.zones) _zone(z, size),
              if (_drawStart != null && _drawNow != null) _drawPreview(size),
              if (widget.mode == MapMode.arrange) ...[
                for (final k in widget.shelves) _shelf(k, size),
                for (final p in widget.plants) _pot(p, size),
              ] else
                // Khi vẽ vùng vẫn thấy mờ cây và kệ, để biết đang vẽ quanh cây nào.
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.35,
                      child: Stack(clipBehavior: Clip.none, children: [
                        for (final k in widget.shelves) _shelf(k, size),
                        for (final p in widget.plants) _pot(p, size),
                      ]),
                    ),
                  ),
                ),
            ],
          );
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: widget.mode == MapMode.zones ? _zoneEditor(map, size) : _dropTarget(map),
          );
        }),
      );

  Widget _base() {
    final c = conditionColor(widget.space.defaultCondition);
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
            child: Text('Còn lại: ${conditionLabel(widget.space.defaultCondition)}',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ),
      ),
    );
  }

  Widget _zone(Zone z, Size size) {
    final r = _rectOf(z.rect, size);
    final c = conditionColor(z.condition);
    // Trộn với màu bề mặt (không trong suốt) để màu vùng không bị lẫn với màu
    // nền "phần còn lại" và khớp với chú giải.
    final fill = Color.alphaBlend(
        c.withValues(alpha: 0.35), Theme.of(context).colorScheme.surface);
    return Positioned.fromRect(
      rect: r,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: c, width: 1.5),
          ),
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text(z.name,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _drawPreview(Size size) {
    final r = rectFromDrag(_drawStart!, _drawNow!, minSide: 0);
    if (r == null) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: _rectOf(r, size),
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
            border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
          ),
        ),
      ),
    );
  }

  /// Chế độ Vẽ vùng: kéo để vẽ vùng mới, chạm vào vùng để đổi loại hoặc xoá.
  Widget _zoneEditor(Widget map, Size size) => GestureDetector(
        key: const Key('zone-editor'),
        behavior: HitTestBehavior.opaque,
        // Góc vùng bắt đầu đúng chỗ ngón tay chạm xuống, không phải chỗ đã đi
        // quá ngưỡng kéo (thấy lệch rõ khi thử trên simulator).
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: (d) {
          final zone = LocationResolver.zoneAt(widget.space, _toNormalized(d.localPosition, size));
          if (zone != null) widget.onTapZone(zone);
        },
        onPanStart: (d) => setState(() {
          _drawStart = _toNormalized(d.localPosition, size);
          _drawNow = _drawStart;
        }),
        onPanUpdate: (d) => setState(() => _drawNow = _toNormalized(d.localPosition, size)),
        onPanEnd: (_) {
          final rect = (_drawStart != null && _drawNow != null)
              ? rectFromDrag(_drawStart!, _drawNow!)
              : null;
          setState(() => _drawStart = _drawNow = null);
          if (rect != null) widget.onDrawZone(rect);
        },
        child: map,
      );

  /// Chế độ Kéo thả: thả cây xuống sơ đồ, hoặc kéo kệ sang chỗ khác.
  Widget _dropTarget(Widget map) => DragTarget<Object>(
        onWillAcceptWithDetails: (d) => d.data is PlantDrag || d.data is ShelfDrag,
        onAcceptWithDetails: (d) {
          final at = _globalToNormalized(d.offset);
          if (at == null) return;
          switch (d.data) {
            case PlantDrag(:final plantId):
              widget.onDropPlant(plantId, at);
            case ShelfDrag(:final shelfId):
              widget.onMoveShelf(shelfId, at);
          }
        },
        builder: (context, candidates, _) => map,
      );

  Widget _shelf(Shelf k, Size size) {
    final count = widget.shelfPlantCount(k.id);
    Widget box({bool highlight = false}) => Container(
          width: shelfSize.width,
          height: shelfSize.height,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: highlight ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline,
              width: highlight ? 2.5 : 1,
              // Viền đậm vẽ ra ngoài để chữ trong kệ không bị xuống dòng.
              strokeAlign: highlight ? BorderSide.strokeAlignOutside : BorderSide.strokeAlignInside,
            ),
            boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(k.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
              Text('${k.tierCount} tầng · $count cây',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: Theme.of(context).textTheme.labelSmall),
              _ShelfOverdue(shelfId: k.id),
            ],
          ),
        );
    return Positioned(
      left: k.position.x * size.width - shelfSize.width / 2,
      top: k.position.y * size.height - shelfSize.height / 2,
      child: DragTarget<PlantDrag>(
        onWillAcceptWithDetails: (_) {
          widget.onShelfHover?.call(k);
          return true;
        },
        onLeave: (_) => widget.onShelfHover?.call(null),
        onAcceptWithDetails: (d) => widget.onDropOnShelf(d.data.plantId, k),
        builder: (context, candidates, _) => Draggable<ShelfDrag>(
          data: ShelfDrag(k.id),
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Transform.translate(
            offset: Offset(-shelfSize.width / 2, -shelfSize.height / 2),
            child: Material(type: MaterialType.transparency, child: box(highlight: true)),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: box()),
          child: Semantics(
            button: true,
            label: 'Kệ ${k.name}',
            child: GestureDetector(
              key: Key('shelf-${k.id}'),
              onTap: () => widget.onTapShelf(k),
              child: box(highlight: candidates.isNotEmpty),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pot(Plant p, Size size) {
    final at = (p.placement as OnMap).point;
    return Positioned(
      left: at.x * size.width - potSize / 2,
      top: at.y * size.height - potSize / 2,
      child: DraggablePot(
        key: Key('pot-${p.id}'),
        plant: p,
        onTap: () => widget.onTapPlant(p),
      ),
    );
  }
}

/// "n quá hạn bón" trên kệ; tự theo dõi trạng thái chăm sóc.
class _ShelfOverdue extends StatelessWidget {
  const _ShelfOverdue({required this.shelfId});

  final String shelfId;

  @override
  Widget build(BuildContext context) {
    final overdue = context.select<CareCubit, int>((c) => c.state.overview.overdueOnShelf(shelfId));
    if (overdue == 0) return const SizedBox.shrink();
    return Text('$overdue quá hạn bón',
        key: Key('shelf-overdue-$shelfId'),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.error));
  }
}
