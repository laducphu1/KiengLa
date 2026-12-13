import 'dart:typed_data';

enum PhotoSize { main, thumb }

/// Ảnh cây. Mỗi lần lưu tạo một cặp tệp có dấu thời gian trong tên, nên đổi ảnh
/// tạo đường dẫn mới và mọi bộ nhớ đệm theo đường dẫn tự hết hạn.
///
/// Đường dẫn ảnh chính: users/{uid}/plants/{plantId}/{stamp}-main.jpg
/// Ảnh nhỏ cùng thư mục: {stamp}-thumb.jpg
abstract interface class PhotoRepository {
  /// Lưu trên máy ngay, tải lên nền khi có mạng. Trả về đường dẫn ảnh chính để
  /// ghi vào `Plant.photoPath`. Nếu có [replacing], ảnh cũ bị xoá.
  Future<String> savePlantPhoto(
    String plantId, {
    required Uint8List main,
    required Uint8List thumb,
    String? replacing,
  });

  /// Null nếu không có trên máy và không tải được (ví dụ mất mạng).
  Future<Uint8List?> loadPhoto(String photoPath, PhotoSize size);

  Future<void> deletePhoto(String photoPath);

  /// Số tệp còn chờ tải lên.
  Stream<int> watchPendingUploads();
}

const _mainSuffix = '-main.jpg';
const _thumbSuffix = '-thumb.jpg';

String plantPhotoPath(String userId, String plantId, int stamp) =>
    'users/$userId/plants/$plantId/$stamp$_mainSuffix';

String photoPathFor(String mainPath, PhotoSize size) => switch (size) {
      PhotoSize.main => mainPath,
      PhotoSize.thumb => mainPath.endsWith(_mainSuffix)
          ? '${mainPath.substring(0, mainPath.length - _mainSuffix.length)}$_thumbSuffix'
          : mainPath,
    };
