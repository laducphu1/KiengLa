import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kieng_la/data/photos/photo_processing.dart';
import 'package:kieng_la/data/photos/photo_repositories.dart';
import 'package:kieng_la/data/photos/upload_queue.dart';
import 'package:kieng_la/domain/repositories/photo_repository.dart';

void main() {
  group('đường dẫn ảnh', () {
    test('ảnh nhỏ nằm cạnh ảnh chính', () {
      final main = plantPhotoPath('u1', 'p1', 1700000000000);
      expect(main, 'users/u1/plants/p1/1700000000000-main.jpg');
      expect(photoPathFor(main, PhotoSize.thumb),
          'users/u1/plants/p1/1700000000000-thumb.jpg');
      expect(photoPathFor(main, PhotoSize.main), main);
    });
  });

  group('UploadQueue', () {
    late Directory dir;
    late List<String> uploaded;
    late bool failing;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('queue_test');
      uploaded = [];
      failing = false;
    });
    tearDown(() => dir.delete(recursive: true));

    File local(String path) => File('${dir.path}/files/$path');

    UploadQueue queue() => UploadQueue(
          stateFile: File('${dir.path}/queue.json'),
          localFileOf: local,
          autoRetry: false,
          drainOnEnqueue: false,
          upload: (path, file) async {
            if (failing) throw const SocketException('offline');
            uploaded.add(path);
          },
        );

    Future<void> writeLocal(String path) async {
      final f = local(path);
      await f.parent.create(recursive: true);
      await f.writeAsBytes([1, 2, 3]);
    }

    test('tải lần lượt rồi bỏ khỏi hàng đợi', () async {
      await writeLocal('a.jpg');
      await writeLocal('b.jpg');
      final q = queue();
      await q.enqueue(['a.jpg', 'b.jpg']);
      expect(q.pending, ['a.jpg', 'b.jpg']);
      await q.drain();
      expect(uploaded, ['a.jpg', 'b.jpg']);
      expect(q.pending, isEmpty);
    });

    test('mất mạng: giữ lại, còn nguyên sau khi mở lại ứng dụng', () async {
      await writeLocal('a.jpg');
      failing = true;
      final q1 = queue();
      await q1.enqueue(['a.jpg']);
      await q1.drain();
      expect(q1.pending, ['a.jpg']);
      q1.dispose();

      // "Mở lại ứng dụng": hàng đợi mới đọc từ tệp trạng thái.
      failing = false;
      final q2 = queue();
      await q2.drain();
      expect(uploaded, ['a.jpg']);
      expect(q2.pending, isEmpty);
    });

    test('tệp trên máy đã bị xoá thì bỏ qua, không kẹt hàng đợi', () async {
      await writeLocal('b.jpg');
      final q = queue();
      await q.enqueue(['gone.jpg', 'b.jpg']);
      await q.drain();
      expect(uploaded, ['b.jpg']);
      expect(q.pending, isEmpty);
    });

    test('đếm số tệp chờ', () async {
      await writeLocal('a.jpg');
      final q = queue();
      final counts = <int>[];
      final sub = q.watchCount().listen(counts.add);
      await pumpEventQueue();
      await q.enqueue(['a.jpg']);
      await q.remove(['a.jpg']);
      await pumpEventQueue();
      await sub.cancel();
      expect(counts, [0, 1, 0]);
    });
  });

  group('ImagePhotoProcessor', () {
    Uint8List jpeg(int w, int h) =>
        img.encodeJpg(img.Image(width: w, height: h));

    test('thu nhỏ ảnh ngang lớn: cạnh dài 1600 và 400', () {
      final out = ImagePhotoProcessor.processSync(jpeg(3200, 2000));
      final main = img.decodeJpg(out.main)!;
      final thumb = img.decodeJpg(out.thumb)!;
      expect((main.width, main.height), (1600, 1000));
      expect((thumb.width, thumb.height), (400, 250));
    });

    test('ảnh dọc thu theo chiều cao; ảnh nhỏ giữ nguyên kích thước', () {
      final tall = img.decodeJpg(ImagePhotoProcessor.processSync(jpeg(900, 1800)).main)!;
      expect((tall.width, tall.height), (800, 1600));
      final small = img.decodeJpg(ImagePhotoProcessor.processSync(jpeg(300, 200)).main)!;
      expect((small.width, small.height), (300, 200));
    });

    test('bỏ EXIF (gồm vị trí GPS) khỏi cả ảnh chính và ảnh nhỏ', () {
      final src = img.Image(width: 2000, height: 1000);
      src.exif.imageIfd['Make'] = img.IfdValueAscii('Apple');
      src.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      final withExif = img.encodeJpg(src);
      expect(img.decodeJpg(withExif)!.exif.isEmpty, isFalse,
          reason: 'ảnh đầu vào phải thật sự có EXIF thì test mới có nghĩa');

      final out = ImagePhotoProcessor.processSync(withExif);
      expect(img.decodeJpg(out.main)!.exif.isEmpty, isTrue);
      expect(img.decodeJpg(out.thumb)!.exif.isEmpty, isTrue);
    });

    test('dữ liệu không phải ảnh thì báo lỗi rõ ràng', () {
      expect(() => ImagePhotoProcessor.processSync(Uint8List.fromList([1, 2, 3])),
          throwsA(isA<PhotoProcessingException>()));
    });
  });

  test('kho ảnh trong bộ nhớ: đổi ảnh tạo đường dẫn mới và xoá ảnh cũ', () async {
    final repo = InMemoryPhotoRepository('u', clock: () => DateTime(2026));
    final a = await repo.savePlantPhoto('p',
        main: Uint8List.fromList([1]), thumb: Uint8List.fromList([2]));
    final b = await repo.savePlantPhoto('p',
        main: Uint8List.fromList([3]), thumb: Uint8List.fromList([4]), replacing: a);
    expect(b, isNot(a));
    expect(await repo.loadPhoto(a, PhotoSize.main), isNull);
    expect(await repo.loadPhoto(b, PhotoSize.thumb), [4]);
  });
}
