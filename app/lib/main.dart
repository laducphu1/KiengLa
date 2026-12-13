import 'app/bootstrap.dart';
import 'app/env.dart';

/// Mặc định chạy bản dev: `flutter run`.
/// Bản prod: `flutter run -t lib/main_prod.dart`.
void main() => bootstrap(AppEnv.dev);
