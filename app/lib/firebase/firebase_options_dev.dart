// TẠM THỜI. Tệp này sẽ bị ghi đè khi chạy (xem README):
//   flutterfire configure --project=<id-du-an-dev> \
//     --out=lib/firebase/firebase_options_dev.dart \
//     --ios-bundle-id=com.example.kiengLa --android-package-name=com.example.kieng_la
//
// Khi chưa cấu hình, bản dev tự chạy với bộ nhớ tạm (dữ liệu mất khi tắt app).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
      'Chưa cấu hình Firebase cho môi trường dev. Chạy flutterfire configure.');
}
