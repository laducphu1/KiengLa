import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/ids.dart';
import '../../domain/logic/placement.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/geometry.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';

enum MapMode { arrange, zones }

class SpacesState extends Equatable {
  const SpacesState({
    this.loaded = false,
    this.spaces = const [],
    this.shelves = const [],
    this.plants = const [],
    this.selectedId,
    this.mode = MapMode.arrange,
  });

  final bool loaded;
  final List<Space> spaces;
  final List<Shelf> shelves;
  final List<Plant> plants;
  final String? selectedId;
  final MapMode mode;

  /// Không gian đang xem; mặc định là không gian đầu tiên theo tên.
  Space? get selected {
    if (spaces.isEmpty) return null;
    for (final s in spaces) {
      if (s.id == selectedId) return s;
    }
    return spaces.first;
  }

  List<Shelf> get shelvesInSelected =>
      [for (final k in shelves) if (k.spaceId == selected?.id) k];

  List<Plant> get plantsOnSelectedMap => [
        for (final p in plants)
          if (p.isAlive && p.placement is OnMap && (p.placement as OnMap).spaceId == selected?.id) p,
      ];

  /// Cây đang nuôi chưa được đặt ở đâu (khay "Chưa đặt").
  List<Plant> get unplaced => [
        for (final p in plants)
          if (p.isAlive && p.placement is Unplaced) p,
      ]..sort((a, b) => foldText(a.cultivarName).compareTo(foldText(b.cultivarName)));

  int plantCountOnShelf(String shelfId) => plants
      .where((p) => p.isAlive && p.placement is OnShelf && (p.placement as OnShelf).shelfId == shelfId)
      .length;

  SpacesState copyWith({
    bool? loaded,
    List<Space>? spaces,
    List<Shelf>? shelves,
    List<Plant>? plants,
    String? selectedId,
    MapMode? mode,
  }) =>
      SpacesState(
        loaded: loaded ?? this.loaded,
        spaces: spaces ?? this.spaces,
        shelves: shelves ?? this.shelves,
        plants: plants ?? this.plants,
        selectedId: selectedId ?? this.selectedId,
        mode: mode ?? this.mode,
      );

  @override
  List<Object?> get props => [loaded, spaces, shelves, plants, selectedId, mode];
}

/// Không gian, vùng, kệ và vị trí cây (S4). Mọi thay đổi ghi thẳng vào kho;
/// trạng thái cập nhật lại qua luồng dữ liệu.
class SpacesCubit extends Cubit<SpacesState> {
  SpacesCubit(this._repos) : super(const SpacesState()) {
    var gotSpaces = false, gotShelves = false, gotPlants = false;
    void markLoaded() {
      if (gotSpaces && gotShelves && gotPlants && !state.loaded) {
        emit(state.copyWith(loaded: true));
      }
    }

    _subs = [
      _repos.spaces.watchAll().listen((v) {
        gotSpaces = true;
        final sorted = [...v]..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
        emit(state.copyWith(spaces: sorted));
        markLoaded();
      }),
      _repos.shelves.watchAll().listen((v) {
        gotShelves = true;
        emit(state.copyWith(shelves: v));
        markLoaded();
      }),
      _repos.plants.watchAll().listen((v) {
        gotPlants = true;
        emit(state.copyWith(plants: v));
        markLoaded();
      }),
    ];
  }

  final Repositories _repos;
  late final List<StreamSubscription<Object?>> _subs;

  Future<void> _savePlants(Iterable<Plant> updates) async {
    for (final p in updates) {
      await _repos.plants.save(p);
    }
  }

  void select(String spaceId) => emit(state.copyWith(selectedId: spaceId));
  void setMode(MapMode mode) => emit(state.copyWith(mode: mode));

  // ---- Không gian ----------------------------------------------------------

  Future<String> createSpace({
    required String name,
    required SpaceShape shape,
    required ZoneCondition defaultCondition,
  }) async {
    final space = Space(
      id: newId(),
      name: name.trim(),
      shape: shape,
      defaultCondition: defaultCondition,
    );
    await _repos.spaces.save(space);
    emit(state.copyWith(selectedId: space.id));
    return space.id;
  }

  Future<void> updateSpace(Space space) => _repos.spaces.save(space);

  /// Cây trong không gian về "Chưa đặt"; kệ của không gian bị xoá theo.
  Future<void> deleteSpace(String spaceId) async {
    final shelfIds = {for (final k in state.shelves) if (k.spaceId == spaceId) k.id};
    await _savePlants(displacedBySpace(state.plants, spaceId, shelfIds));
    for (final id in shelfIds) {
      await _repos.shelves.delete(id);
    }
    await _repos.spaces.delete(spaceId);
  }

  // ---- Vùng ----------------------------------------------------------------

  Future<void> addZone(NormalizedRect rect, ZoneCondition condition) async {
    final space = state.selected;
    if (space == null) return;
    final sameKind = space.zones.where((z) => z.condition == condition).length;
    final name = sameKind == 0 ? conditionLabel(condition) : '${conditionLabel(condition)} ${sameKind + 1}';
    await _repos.spaces.save(space.copyWith(zones: [
      ...space.zones,
      Zone(id: newId(), name: name, condition: condition, rect: rect),
    ]));
  }

  Future<void> changeZone(String zoneId, ZoneCondition condition) async {
    final space = state.selected;
    if (space == null) return;
    await _repos.spaces.save(space.copyWith(zones: [
      for (final z in space.zones)
        z.id == zoneId
            ? Zone(id: z.id, name: conditionLabel(condition), condition: condition, rect: z.rect)
            : z,
    ]));
  }

  Future<void> deleteZone(String zoneId) async {
    final space = state.selected;
    if (space == null) return;
    await _repos.spaces.save(
        space.copyWith(zones: [for (final z in space.zones) if (z.id != zoneId) z]));
  }

  // ---- Kệ ------------------------------------------------------------------

  Future<String?> addShelf({required String name, required int tierCount}) async {
    final space = state.selected;
    if (space == null) return null;
    final shelf = Shelf(
      id: newId(),
      spaceId: space.id,
      name: name.trim(),
      position: const NormalizedPoint(0.5, 0.5),
      tierCount: tierCount,
    );
    await _repos.shelves.save(shelf);
    return shelf.id;
  }

  Future<void> moveShelf(String shelfId, NormalizedPoint to) async {
    final shelf = state.shelves.where((k) => k.id == shelfId).firstOrNull;
    if (shelf != null) await _repos.shelves.save(shelf.copyWith(position: to));
  }

  /// Giảm số tầng thì cây trên tầng bị bỏ về "Chưa đặt".
  Future<void> updateShelf(String shelfId, {required String name, required int tierCount}) async {
    final shelf = state.shelves.where((k) => k.id == shelfId).firstOrNull;
    if (shelf == null) return;
    if (tierCount < shelf.tierCount) {
      await _savePlants(displacedByShelf(state.plants, shelfId, newTierCount: tierCount));
    }
    await _repos.shelves.save(shelf.copyWith(name: name.trim(), tierCount: tierCount));
  }

  Future<void> deleteShelf(String shelfId) async {
    await _savePlants(displacedByShelf(state.plants, shelfId));
    await _repos.shelves.delete(shelfId);
  }

  // ---- Đặt cây -------------------------------------------------------------

  Future<void> dropOnMap(String plantId, NormalizedPoint at) async {
    final space = state.selected;
    if (space == null) return;
    await _savePlants(placeOnMap(state.plants, plantId, space.id, at));
  }

  Future<void> dropOnShelf(String plantId, String shelfId, int tier, {int? index}) =>
      _savePlants(placeOnShelf(state.plants, plantId, shelfId, tier, index: index));

  Future<void> unplacePlant(String plantId) => _savePlants(unplace(state.plants, plantId));

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
