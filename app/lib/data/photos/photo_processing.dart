import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Cạnh dài tối đa của ảnh chính và ảnh nhỏ (quyết định chung số 6).
const mainMaxSide = 1600;
const thumbMaxSide = 400;

class ProcessedPhoto {
  const ProcessedPhoto({required this.main, required this.thumb});

  final Uint8List main;
  final Uint8List thumb;
}

class PhotoProcessingException implements Exception {
  const PhotoProcessingException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class PhotoProcessor {
  Future<ProcessedPhoto> process(Uint8List picked);
}

/// Xoay theo EXIF, thu nhỏ, mã hoá JPEG; chạy trên isolate riêng để giao diện
/// không bị khựng.
class ImagePhotoProcessor implements PhotoProcessor {
  const ImagePhotoProcessor();

  @override
  Future<ProcessedPhoto> process(Uint8List picked) =>
      Isolate.run(() => processSync(picked));

  static ProcessedPhoto processSync(Uint8List picked) {
    final decoded = img.decodeImage(picked);
    if (decoded == null) {
      throw const PhotoProcessingException('Không đọc được ảnh này.');
    }
    final oriented = img.bakeOrientation(decoded);
    return ProcessedPhoto(
      main: img.encodeJpg(_withoutMetadata(_fit(oriented, mainMaxSide)), quality: 85),
      thumb: img.encodeJpg(_withoutMetadata(_fit(oriented, thumbMaxSide)), quality: 80),
    );
  }

  /// Bỏ toàn bộ EXIF, gồm vị trí GPS: ảnh chụp ở nhà sẽ lộ địa chỉ nhà nếu
  /// giữ lại khi tải lên. Hướng xoay đã được áp vào điểm ảnh ở bước trước.
  static img.Image _withoutMetadata(img.Image image) {
    image.exif = img.ExifData();
    return image;
  }

  static img.Image _fit(img.Image image, int maxSide) {
    final longest = image.width > image.height ? image.width : image.height;
    if (longest <= maxSide) return image;
    return image.width >= image.height
        ? img.copyResize(image, width: maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxSide, interpolation: img.Interpolation.average);
  }
}

enum PhotoPickSource { camera, gallery }

abstract interface class PhotoPicker {
  /// Null nếu người dùng huỷ.
  Future<Uint8List?> pick(PhotoPickSource source);
}

class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pick(PhotoPickSource source) async {
    // Thu nhỏ ngay khi chọn (nhanh, làm bằng mã gốc) để giải mã sau đó nhẹ.
    // Đặt kích thước buộc iOS trả về JPEG thay vì HEIC.
    final file = await _picker.pickImage(
      source: source == PhotoPickSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: mainMaxSide.toDouble(),
      maxHeight: mainMaxSide.toDouble(),
      imageQuality: 92,
    );
    return file?.readAsBytes();
  }
}
