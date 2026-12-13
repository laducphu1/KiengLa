// TẠM THỜI. Tệp này sẽ bị ghi đè khi chạy (xem README):
//   flutterfire configure --project=<id-du-an-prod> \
//     --out=lib/firebase/firebase_options_prod.dart \
//     --ios-bundle-id=com.example.kiengLa --android-package-name=com.example.kieng_la
//
// Bản prod KHÔNG chạy khi chưa cấu hình, để không bao giờ lưu dữ liệu thật vào
// bộ nhớ tạm.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
      'Chưa cấu hình Firebase cho môi trường prod. Chạy flutterfire configure.');
}
