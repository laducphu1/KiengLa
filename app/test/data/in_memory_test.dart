import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/domain/models/care.dart';

void main() {
  test('watchAll phát ảnh chụp hiện tại rồi mỗi lần thay đổi', () async {
    final repo = InMemoryRepository<FertilizerType>((e) => e.id);
    final seen = <List<String>>[];
    final sub = repo.watchAll().listen((l) => seen.add([for (final f in l) f.name]));

    await pumpEventQueue();
    await repo.save(const FertilizerType(id: 'a', name: 'NPK'));
    await repo.save(const FertilizerType(id: 'a', name: 'NPK 20-20-20'));
    await repo.delete('a');
    await repo.delete('không có');
    await pumpEventQueue();
    await sub.cancel();

    expect(seen, [
      <String>[],
      ['NPK'],
      ['NPK 20-20-20'],
      <String>[],
    ]);
  });

  test('cùng người dùng nhận lại cùng bộ kho', () async {
    final backend = InMemoryBackend();
    final uid = await backend.auth.ensureSignedIn();
    expect(await backend.auth.ensureSignedIn(), uid);
    expect(identical(backend.repositoriesFor(uid), backend.repositoriesFor(uid)), isTrue);
  });
}
