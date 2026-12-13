import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';
import 'package:kieng_la/presentation/care/care_cubit.dart';

void main() {
  late Repositories repos;
  late DateTime now;
  late CareCubit cubit;

  setUp(() async {
    final backend = InMemoryBackend();
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
    await repos.plants.save(Plant(
        id: 'a', code: 'KL-0001', cultivarName: 'Anthurium', purchaseDate: DateTime(2026, 1, 1)));
    now = DateTime(2026, 12, 12, 23, 50);
    cubit = CareCubit(repos, clock: () => now);
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() => cubit.close());

  test('đã tải đủ cây và nhật ký thì báo loaded; cây chưa bón đến hạn hôm nay', () {
    expect(cubit.state.loaded, isTrue);
    expect(cubit.state.overview.dueFertilize.single.plantId, 'a');
  });

  test('ghi một bản ghi, bỏ ID trùng; danh sách rỗng thì không ghi', () async {
    final e = await cubit.log(type: CareTaskType.water, plantIds: ['a', 'a'], note: '  ');
    expect(e!.plantIds, ['a']);
    expect(e.note, isNull);
    expect(e.fertilizerTypeId, isNull);
    expect(await cubit.log(type: CareTaskType.water, plantIds: const []), isNull);
    expect(await repos.careEvents.watchAll().first, hasLength(1));
  });

  test('qua nửa đêm, mở lại ứng dụng thì tính lại ngày', () async {
    await cubit.fertilize(['a']);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.overview.dueFertilize, isEmpty);

    now = DateTime(2026, 12, 26, 8);
    cubit.refreshDay();
    expect(cubit.state.today, DateTime(2026, 12, 26));
    expect(cubit.state.overview.dueFertilize.single.daysOverdue, 0);
  });

  test('đặt rồi bỏ chu kỳ dùng cùng một ID lịch', () async {
    await cubit.setFertilizeInterval(const PlantTarget('a'), 7);
    await cubit.setFertilizeInterval(const PlantTarget('a'), 10);
    final all = await repos.schedules.watchAll().first;
    expect(all.single.intervalDays, 10);
    await cubit.setFertilizeInterval(const PlantTarget('a'), null);
    expect(await repos.schedules.watchAll().first, isEmpty);
  });
}
