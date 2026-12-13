import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/data/in_memory/in_memory_backend.dart';
import 'package:kieng_la/data/photos/photo_repositories.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/repositories/repositories.dart';
import 'package:kieng_la/presentation/plant_form/plant_form_cubit.dart';

import 'fakes.dart';

void main() {
  late Repositories repos;
  late FakePhotoProcessor processor;
  final now = DateTime(2026, 12, 11, 17, 30);

  setUp(() async {
    final backend = InMemoryBackend();
    repos = backend.repositoriesFor(await backend.auth.ensureSignedIn());
    processor = FakePhotoProcessor();
  });

  PlantFormCubit newForm({Plant? existing}) => PlantFormCubit(
        repositories: repos,
        processor: processor,
        existing: existing,
        clock: () => now,
      );

  Future<Plant> addPlant(String name) async {
    final c = newForm();
    await c.photoPicked(tinyPng);
    c.cultivarNameChanged(name);
    await c.save();
    final all = await repos.plants.watchAll().first;
    return all.firstWhere((p) => p.code == c.state.savedCode);
  }

  test('chỉ lưu được khi có ảnh và tên dòng; ngày mua mặc định hôm nay', () async {
    final c = newForm();
    expect(c.state.purchaseDate, DateTime(2026, 12, 11));
    expect(c.state.canSave, isFalse);
    c.cultivarNameChanged('  ');
    await c.photoPicked(tinyPng);
    expect(c.state.canSave, isFalse, reason: 'tên chỉ có khoảng trắng');
    c.cultivarNameChanged('Anthurium');
    expect(c.state.canSave, isTrue);
  });

  test('lưu cây mới: cấp mã tăng dần, có ảnh, không có vị trí', () async {
    final a = await addPlant('  Anthurium clarinervium ');
    final b = await addPlant('Monstera');
    expect(a.code, 'KL-0001');
    expect(b.code, 'KL-0002');
    expect(a.cultivarName, 'Anthurium clarinervium');
    expect(a.placement, const Unplaced());
    expect(a.photoPath, isNotNull);
    expect(await repos.photos.loadPhoto(a.photoPath!, PhotoSize.thumb), isNotNull);
  });

  test('ngày mua sau hôm nay bị kéo về hôm nay', () {
    final c = newForm()..purchaseDateChanged(DateTime(2027, 1, 1));
    expect(c.state.purchaseDate, DateTime(2026, 12, 11));
    c.purchaseDateChanged(DateTime(2026, 3, 12, 9));
    expect(c.state.purchaseDate, DateTime(2026, 3, 12));
  });

  test('sửa: giữ mã và trạng thái, xoá được trường tuỳ chọn, đổi ảnh thì xoá ảnh cũ',
      () async {
    final original = await addPlant('Anthurium');
    final withSeller = await () async {
      final c = newForm(existing: original)
        ..sellerChanged('Vườn A')
        ..priceChanged('450000');
      await c.save();
      return (await repos.plants.watchAll().first).single;
    }();
    expect(withSeller.seller, 'Vườn A');
    expect(withSeller.priceVnd, 450000);

    final c = newForm(existing: withSeller.copyWith(status: PlantStatus.dead));
    expect(c.state.seller, 'Vườn A');
    c
      ..sellerChanged('')
      ..cultivarNameChanged('Anthurium warocqueanum');
    await c.photoPicked(Uint8List.fromList([...tinyPng]));
    await c.save();

    final saved = (await repos.plants.watchAll().first).single;
    expect(saved.code, original.code);
    expect(saved.status, PlantStatus.dead);
    expect(saved.seller, isNull);
    expect(saved.cultivarName, 'Anthurium warocqueanum');
    expect(saved.photoPath, isNot(original.photoPath));
    final photos = repos.photos as InMemoryPhotoRepository;
    expect(await photos.loadPhoto(original.photoPath!, PhotoSize.main), isNull);
  });

  test('ảnh không đọc được thì báo lỗi và chưa cho lưu', () async {
    processor.fail = true;
    final c = newForm()..cultivarNameChanged('X');
    await c.photoPicked(Uint8List.fromList([1, 2, 3]));
    expect(c.state.error, 'Không đọc được ảnh này.');
    expect(c.state.canSave, isFalse);
  });
}
