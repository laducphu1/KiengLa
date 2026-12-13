import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kieng_la/data/photos/photo_processing.dart';

/// Ảnh PNG 4x4 hợp lệ để Image.memory giải mã được trong test.
final Uint8List tinyPng = img.encodePng(img.Image(width: 4, height: 4));

class FakePhotoPicker implements PhotoPicker {
  Uint8List? next = tinyPng;
  final picked = <PhotoPickSource>[];

  @override
  Future<Uint8List?> pick(PhotoPickSource source) async {
    picked.add(source);
    return next;
  }
}

/// Không giải mã ảnh thật: trả nguyên dữ liệu, hoặc báo lỗi khi [fail].
class FakePhotoProcessor implements PhotoProcessor {
  bool fail = false;

  @override
  Future<ProcessedPhoto> process(Uint8List picked) async {
    if (fail) throw const PhotoProcessingException('Không đọc được ảnh này.');
    return ProcessedPhoto(main: picked, thumb: picked);
  }
}
