import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';

/// Bộ lọc dạng chip: cây đang nuôi (mặc định), theo không gian, chưa đặt,
/// hoặc cây không còn nuôi (đã chết, đã bán/tặng; hồ sơ vẫn giữ, FR1.8).
sealed class CollectionFilter extends Equatable {
  const CollectionFilter();

  @override
  List<Object?> get props => const [];
}

class AliveFilter extends CollectionFilter {
  const AliveFilter();
}

class SpaceFilter extends CollectionFilter {
  const SpaceFilter(this.spaceId);

  final String spaceId;

  @override
  List<Object?> get props => [spaceId];
}

class UnplacedFilter extends CollectionFilter {
  const UnplacedFilter();
}

class NotAliveFilter extends CollectionFilter {
  const NotAliveFilter();
}

/// Mọi cây, kể cả đã chết hoặc đã bán/tặng; dùng khi tìm không thấy trong mục đang chọn.
class AllFilter extends CollectionFilter {
  const AllFilter();
}

class CollectionState extends Equatable {
  const CollectionState({
    this.loaded = false,
    this.plants = const [],
    this.spaces = const [],
    this.shelves = const [],
    this.query = '',
    this.filter = const AliveFilter(),
  });

  final bool loaded;
  final List<Plant> plants;
  final List<Space> spaces;

  final List<Shelf> shelves;

  /// Không gian chứa mỗi kệ, để lọc cây trên kệ theo không gian.
  Map<String, String> get shelfSpace => {for (final s in shelves) s.id: s.spaceId};
  final String query;
  final CollectionFilter filter;

  int get aliveCount => plants.where((p) => p.isAlive).length;

  String? _spaceOf(Plant p) => switch (p.placement) {
        Unplaced() => null,
        OnMap(:final spaceId) => spaceId,
        OnShelf(:final shelfId) => shelfSpace[shelfId],
      };

  /// Số cây của một bộ lọc (không tính ô tìm kiếm), hiện trên chip.
  int countFor(CollectionFilter f) => plants.where((p) => _passesFilter(p, f)).length;

  bool _passes(Plant p) => _passesFilter(p, filter);

  bool _passesFilter(Plant p, CollectionFilter filter) => switch (filter) {
        AliveFilter() => p.isAlive,
        SpaceFilter(:final spaceId) => p.isAlive && _spaceOf(p) == spaceId,
        UnplacedFilter() => p.isAlive && p.placement is Unplaced,
        NotAliveFilter() => !p.isAlive,
        AllFilter() => true,
      };

  /// Cây hiển thị, theo tên dòng A–Z (không dấu), rồi theo mã.
  List<Plant> get visible {
    final list = plants.where((p) => _passes(p) && plantMatches(p, query)).toList();
    list.sort((a, b) {
      final byName = foldText(a.cultivarName).compareTo(foldText(b.cultivarName));
      return byName != 0 ? byName : a.code.compareTo(b.code);
    });
    return list;
  }

  CollectionState copyWith({
    bool? loaded,
    List<Plant>? plants,
    List<Space>? spaces,
    List<Shelf>? shelves,
    String? query,
    CollectionFilter? filter,
  }) =>
      CollectionState(
        loaded: loaded ?? this.loaded,
        plants: plants ?? this.plants,
        spaces: spaces ?? this.spaces,
        shelves: shelves ?? this.shelves,
        query: query ?? this.query,
        filter: filter ?? this.filter,
      );

  @override
  List<Object?> get props => [loaded, plants, spaces, shelves, query, filter];
}

class CollectionCubit extends Cubit<CollectionState> {
  CollectionCubit(Repositories repos) : super(const CollectionState()) {
    _subs = [
      repos.plants.watchAll().listen(
          (plants) => emit(state.copyWith(plants: plants, loaded: true))),
      repos.spaces.watchAll().listen((spaces) {
        // Không gian bị xoá thì bỏ bộ lọc đang trỏ tới nó.
        final f = state.filter;
        final stale = f is SpaceFilter && spaces.every((s) => s.id != f.spaceId);
        emit(state.copyWith(
            spaces: spaces, filter: stale ? const AliveFilter() : null));
      }),
      repos.shelves.watchAll().listen((shelves) => emit(state.copyWith(shelves: shelves))),
    ];
  }

  late final List<StreamSubscription<Object?>> _subs;

  void setQuery(String q) => emit(state.copyWith(query: q));
  void setFilter(CollectionFilter f) => emit(state.copyWith(filter: f));

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
