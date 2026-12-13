import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

import '../firebase/firebase_options_dev.dart' as dev_options;
import '../firebase/firebase_options_prod.dart' as prod_options;

/// Hai môi trường dùng hai dự án Firebase tách biệt (M0).
enum AppEnv {
  dev,
  prod;

  bool get isDev => this == AppEnv.dev;

  /// Ném [UnsupportedError] khi môi trường chưa được cấu hình.
  FirebaseOptions firebaseOptions() => switch (this) {
        AppEnv.dev => dev_options.DefaultFirebaseOptions.currentPlatform,
        AppEnv.prod => prod_options.DefaultFirebaseOptions.currentPlatform,
      };
}
