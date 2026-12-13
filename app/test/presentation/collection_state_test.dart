import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/space.dart';
import 'package:kieng_la/presentation/collection/collection_cubit.dart';

void main() {
  Plant plant(String id, String name, PlantPlacement p, {PlantStatus status = PlantStatus.alive}) => Plant(
      id: id, code: 'KL-$id', cultivarName: name, purchaseDate: DateTime(2026, 1, 1), placement: p, status: status);

  final state = CollectionState(
    loaded: true,
    spaces: const [Space(id: 's1', name: 'Ban công', defaultCondition: ZoneCondition.rainExposed, zones: [])],
    shelves: const [Shelf(id: 'k1', spaceId: 's1', name: 'Kệ sắt', tierCount: 2, position: NormalizedPoint(0.5, 0.5))],
    plants: [
      plant('1', 'Philodendron gloriosum', const OnMap(spaceId: 's1', point: NormalizedPoint(0.2, 0.2))),
      plant('2', 'Philodendron Pink Princess', const OnShelf(shelfId: 'k1', tier: 0, order: 0)),
      plant('3', 'Monstera', const Unplaced()),
      plant('4', 'Philodendron verrucosum', const Unplaced(), status: PlantStatus.dead),
    ],
  );

  test('chip đếm số cây của từng bộ lọc, không tính ô tìm kiếm', () {
    final s = state.copyWith(query: 'philo');
    expect(s.countFor(const AliveFilter()), 3);
    expect(s.countFor(const SpaceFilter('s1')), 2, reason: 'cây trên kệ tính vào không gian của kệ');
    expect(s.countFor(const UnplacedFilter()), 1);
    expect(s.countFor(const NotAliveFilter()), 1);
    expect(s.countFor(const AllFilter()), 4);
  });

  test('tìm trong tất cả cây thấy cả cây đã chết', () {
    final s = state.copyWith(query: 'philo');
    expect(s.visible.map((p) => p.id), ['1', '2']);
    expect(s.copyWith(filter: const AllFilter()).visible.map((p) => p.id), ['1', '2', '4']);
  });
}
