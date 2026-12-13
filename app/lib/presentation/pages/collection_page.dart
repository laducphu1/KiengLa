import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/location_resolver.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../care/care_cubit.dart';
import '../collection/collection_cubit.dart';
import '../common/plant_photo.dart';
import '../plant_detail/plant_detail_page.dart';
import '../plant_form/plant_form_page.dart';
import 'today_weather.dart';

/// S2 Bộ sưu tập: lưới thẻ ảnh có tên dòng, ngày mua, thời gian đã nuôi và chỗ
/// đặt, để tìm lại thông tin trong tối đa 2 chạm (H4). Theo bản thiết kế
/// "Kiểng lá — màn Bộ sưu tập".
class CollectionPage extends StatelessWidget {
  const CollectionPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CollectionCubit(context.read<Repositories>()),
    child: const _CollectionView(),
  );
}

class _CollectionView extends StatelessWidget {
  const _CollectionView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CollectionCubit>().state;
    final overdue = context.select<CareCubit, int>(
      (c) => c.state.overview.overduePlantIds.length,
    );
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final visible = state.visible;
    final query = state.query.trim();
    final summary = !state.loaded
        ? ''
        : state.plants.isEmpty
        ? 'Chưa có cây nào'
        : state.filter is NotAliveFilter
        ? '${state.countFor(const NotAliveFilter())} cây không còn nuôi'
        : '${state.aliveCount} cây đang nuôi${overdue > 0 ? ' · $overdue quá hạn bón' : ''}';
    final resolver = LocationResolver(
      spaces: state.spaces,
      shelves: state.shelves,
    );
    final offerAll = query.isNotEmpty && state.filter is! AllFilter;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        centerTitle: false,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bộ sưu tập',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (summary.isNotEmpty)
              Text(
                summary,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : state.plants.isEmpty
          ? const _EmptyCollection()
          : CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: _SearchBox()),
                SliverToBoxAdapter(child: _FilterChips(state: state)),
                if (query.isNotEmpty && visible.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _Note('${visible.length} cây khớp “$query”'),
                  ),
                if (state.filter is NotAliveFilter && visible.isNotEmpty)
                  const SliverToBoxAdapter(
                    child: _Note('Giữ lại để xem nhật ký và rút kinh nghiệm.'),
                  ),
                if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                      child: Text(
                        query.isEmpty
                            ? 'Không có cây nào trong mục này.'
                            : 'Không tìm thấy cây khớp “$query”.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.66,
                          ),
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final p = visible[i];
                        return PlantCard(
                          plant: p,
                          where: _placeLabel(p, resolver, state.shelves),
                          condition: resolver.resolve(p)?.condition,
                        );
                      },
                    ),
                  ),
                if (offerAll) const SliverToBoxAdapter(child: _SearchAllCard()),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
    );
  }
}

/// Chỗ đặt ngắn cho thẻ cây: "Ban công · Mái che", "Kệ sắt · tầng 2", "Chưa đặt chỗ".
String _placeLabel(Plant p, LocationResolver resolver, List<Shelf> shelves) {
  final loc = resolver.resolve(p);
  return switch (p.placement) {
    Unplaced() => 'Chưa đặt chỗ',
    OnMap() =>
      loc == null
          ? 'Không gian đã bị xoá'
          : '${loc.space.name} · ${loc.zone?.name ?? conditionLabel(loc.condition)}',
    OnShelf(:final shelfId, :final tier) => () {
      final shelf = shelves.where((k) => k.id == shelfId).firstOrNull;
      return shelf == null
          ? 'Kệ đã bị xoá'
          : '${shelf.name} · tầng ${tier + 1}';
    }(),
  };
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _SearchBox extends StatefulWidget {
  const _SearchBox();

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cubit = context.read<CollectionCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      // TextField thay cho SearchBar vì SearchBar không tắt được tự sửa chính tả:
      // iOS đổi "philo" thành "phill" khi rời ô (tên Latin của cây hay bị sửa sai).
      child: TextField(
        key: const Key('collection-search'),
        controller: _controller,
        autocorrect: false,
        enableSuggestions: false,
        smartQuotesType: SmartQuotesType.disabled,
        textInputAction: TextInputAction.search,
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        onChanged: (q) {
          cubit.setQuery(q);
          setState(() {});
        },
        decoration: InputDecoration(
          hintText: 'Tìm tên dòng, mã ID, người bán',
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: 8),
            child: Icon(Icons.search),
          ),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  key: const Key('collection-search-clear'),
                  tooltip: 'Xoá tìm kiếm',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _controller.clear();
                    cubit.setQuery('');
                    setState(() {});
                  },
                ),
          filled: true,
          fillColor: scheme.surfaceContainerHigh,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.state});

  final CollectionState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CollectionCubit>();
    Widget chip(String label, CollectionFilter f) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: _SelectedIntoView(
        selected: state.filter == f,
        child: ChoiceChip(
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(width: 6),
              Opacity(opacity: 0.75, child: Text('${state.countFor(f)}')),
            ],
          ),
          selected: state.filter == f,
          onSelected: (_) => cubit.setFilter(f),
        ),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
      child: Row(
        children: [
          chip('Đang nuôi', const AliveFilter()),
          for (final s in state.spaces) chip(s.name, SpaceFilter(s.id)),
          chip('Chưa đặt', const UnplacedFilter()),
          chip('Không còn nuôi', const NotAliveFilter()),
          chip('Tất cả', const AllFilter()),
        ],
      ),
    );
  }
}

/// Cuộn hàng chip để chip vừa được chọn nằm trong khung nhìn (ví dụ khi bấm
/// "Tìm trong tất cả cây" thì chip "Tất cả" ở cuối hàng).
class _SelectedIntoView extends StatefulWidget {
  const _SelectedIntoView({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  State<_SelectedIntoView> createState() => _SelectedIntoViewState();
}

class _SelectedIntoViewState extends State<_SelectedIntoView> {
  @override
  void didUpdateWidget(_SelectedIntoView old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tìm không thấy trong mục đang chọn: mời tìm cả cây đã chết, đã bán/tặng.
class _SearchAllCard extends StatelessWidget {
  const _SearchAllCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('search-all-card'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Không thấy cây cần tìm?', style: text.titleSmall),
          const SizedBox(height: 2),
          Text(
            'Tìm cả cây đã chết hoặc đã bán, tặng:',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('search-all'),
            onPressed: () =>
                context.read<CollectionCubit>().setFilter(const AllFilter()),
            child: const Text('Tìm trong tất cả cây'),
          ),
        ],
      ),
    );
  }
}

/// Ma trận chuyển ảnh sang xám, cho cây không còn nuôi.
const _grayscale = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

class PlantCard extends StatelessWidget {
  const PlantCard({super.key, required this.plant, this.where, this.condition});

  final Plant plant;

  /// Chỗ đặt ngắn, ví dụ "Ban công · Mái che"; không hiện với cây không còn nuôi.
  final String? where;
  final ZoneCondition? condition;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final quiet = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final overdue = context.select<CareCubit, int>(
      (c) => c.state.overview.fertilize[plant.id]?.daysOverdue ?? 0,
    );
    final owned = formatOwned(plant.purchaseDate, DateTime.now());
    final ownedShort = owned.startsWith('Nuôi ')
        ? owned.substring(5)
        : owned.toLowerCase();
    Widget badge(String label, Color bg, Color fg, {Key? key}) => Positioned(
      left: 6,
      top: 6,
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: text.labelSmall?.copyWith(color: fg)),
      ),
    );
    Widget photo = PlantPhoto(photoPath: plant.photoPath);
    if (!plant.isAlive) {
      photo = Opacity(
        opacity: 0.55,
        child: ColorFiltered(colorFilter: _grayscale, child: photo),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => openPlantDetail(context, plant.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  photo,
                  if (!plant.isAlive)
                    badge(
                      _statusLabel(plant.status),
                      scheme.inverseSurface,
                      scheme.onInverseSurface,
                    )
                  else if (overdue > 0)
                    badge(
                      'Quá hạn $overdue ngày',
                      scheme.error,
                      scheme.onError,
                      key: Key('card-overdue-${plant.id}'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plant.cultivarName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  Text(
                    'Mua ${formatMonthYear(plant.purchaseDate)} · $ownedShort',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: quiet,
                  ),
                  if (plant.isAlive && where != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (condition != null) ...[
                          ZoneDot(condition!),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            where!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(PlantStatus s) => switch (s) {
  PlantStatus.alive => 'Đang nuôi',
  PlantStatus.dead => 'Đã chết',
  PlantStatus.givenAway => 'Đã bán, tặng',
};

class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.eco_outlined,
                size: 48,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text('Thêm cây đầu tiên', style: text.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Mỗi cây chỉ cần ảnh, tên dòng và ngày mua. Mã ID như KL-0001 được cấp tự động.',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => addPlantAndReport(context),
              icon: const Icon(Icons.add),
              label: const Text('Thêm cây'),
            ),
            const SizedBox(height: 16),
            Text(
              'Sau đó kéo cây vào đúng chỗ trong tab Không gian để nhận việc theo vùng.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mở màn Thêm cây; lưu xong thì báo mã cây vừa tạo.
Future<void> addPlantAndReport(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final code = await openPlantForm(context);
  if (code != null) {
    messenger.showSnackBar(SnackBar(content: Text('Đã lưu cây $code')));
  }
}
