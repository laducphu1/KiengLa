import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../domain/repositories/photo_repository.dart';
import 'upload_queue.dart';

/// Kho ảnh trong bộ nhớ: test và bản dev chưa cấu hình Firebase.
class InMemoryPhotoRepository implements PhotoRepository {
  InMemoryPhotoRepository(this.userId, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final String userId;
  final DateTime Function() _clock;
  final Map<String, Uint8List> files = {};
  int _lastStamp = 0;

  int _stamp() {
    // Bảo đảm tăng dần kể cả khi lưu hai lần trong cùng một mili giây.
    final now = _clock().millisecondsSinceEpoch;
    _lastStamp = now > _lastStamp ? now : _lastStamp + 1;
    return _lastStamp;
  }

  @override
  Future<String> savePlantPhoto(String plantId,
      {required Uint8List main, required Uint8List thumb, String? replacing}) async {
    final path = plantPhotoPath(userId, plantId, _stamp());
    files[path] = main;
    files[photoPathFor(path, PhotoSize.thumb)] = thumb;
    if (replacing != null) await deletePhoto(replacing);
    return path;
  }

  @override
  Future<Uint8List?> loadPhoto(String photoPath, PhotoSize size) async =>
      files[photoPathFor(photoPath, size)];

  @override
  Future<void> deletePhoto(String photoPath) async {
    files.remove(photoPath);
    files.remove(photoPathFor(photoPath, PhotoSize.thumb));
  }

  @override
  Stream<int> watchPendingUploads() => Stream.value(0);
}

/// Ảnh ghi ra máy trước (dưới [localRoot], cùng đường dẫn như trên Storage),
/// rồi [UploadQueue] tải lên. Máy mới chưa có ảnh thì tải về và lưu lại.
class FirebasePhotoRepository implements PhotoRepository {
  FirebasePhotoRepository({
    required this.userId,
    required this.localRoot,
    FirebaseStorage? storage,
    UploadQueue? queue,
  }) : _storage = storage ?? FirebaseStorage.instance {
    _queue = queue ??
        UploadQueue(
          stateFile: File('${localRoot.path}/upload_queue_$userId.json'),
          localFileOf: _localFile,
          upload: (path, file) => _storage
              .ref(path)
              .putFile(file, SettableMetadata(contentType: 'image/jpeg')),
        );
    unawaited(_queue.start());
  }

  final String userId;
  final Directory localRoot;
  final FirebaseStorage _storage;
  late final UploadQueue _queue;
  int _lastStamp = 0;

  /// Giới hạn khi tải ảnh về; khớp giới hạn 5 MB của quy tắc Storage.
  static const _maxDownloadBytes = 5 * 1024 * 1024;

  File _localFile(String storagePath) => File('${localRoot.path}/$storagePath');

  int _stamp() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastStamp = now > _lastStamp ? now : _lastStamp + 1;
    return _lastStamp;
  }

  @override
  Future<String> savePlantPhoto(String plantId,
      {required Uint8List main, required Uint8List thumb, String? replacing}) async {
    final mainPath = plantPhotoPath(userId, plantId, _stamp());
    final thumbPath = photoPathFor(mainPath, PhotoSize.thumb);
    for (final (path, bytes) in [(mainPath, main), (thumbPath, thumb)]) {
      final file = _localFile(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
    }
    await _queue.enqueue([thumbPath, mainPath]); // ảnh nhỏ trước: hiện sớm hơn trên máy khác
    if (replacing != null) unawaited(deletePhoto(replacing));
    return mainPath;
  }

  @override
  Future<Uint8List?> loadPhoto(String photoPath, PhotoSize size) async {
    final path = photoPathFor(photoPath, size);
    final file = _localFile(path);
    if (await file.exists()) return file.readAsBytes();
    try {
      final bytes = await _storage.ref(path).getData(_maxDownloadBytes);
      if (bytes == null) return null;
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      return bytes;
    } catch (e) {
      debugPrint('Không tải được ảnh $path: $e');
      return null;
    }
  }

  /// Xoá trên máy và khỏi hàng đợi ngay; xoá trên Storage khi có mạng.
  /// Giới hạn: nếu lúc xoá đang mất mạng, tệp trên Storage còn lại (dọn ở M5).
  @override
  Future<void> deletePhoto(String photoPath) async {
    final paths = [photoPath, photoPathFor(photoPath, PhotoSize.thumb)];
    await _queue.remove(paths);
    for (final path in paths) {
      final file = _localFile(path);
      if (await file.exists()) await file.delete();
      unawaited(_storage.ref(path).delete().catchError((Object e) {
        debugPrint('Chưa xoá được $path trên Storage: $e');
      }));
    }
  }

  @override
  Stream<int> watchPendingUploads() => _queue.watchCount();
}
