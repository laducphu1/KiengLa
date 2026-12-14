import '../models/care.dart';
import '../models/plant.dart';
import '../models/settings.dart';
import '../models/space.dart';
import '../models/weather.dart';
import 'photo_repository.dart';

export 'photo_repository.dart';

/// Kho dữ liệu cho một loại thực thể của MỘT người dùng.
///
/// [save] trả về ngay sau khi bản ghi vào bộ nhớ cục bộ, không chờ máy chủ,
/// để thao tác một chạm vẫn tức thì khi mất mạng (NFR1, NFR14).
abstract interface class EntityRepository<T> {
  Stream<List<T>> watchAll();
  Future<void> save(T entity);
  Future<void> delete(String id);
}

typedef PlantRepository = EntityRepository<Plant>;
typedef SpaceRepository = EntityRepository<Space>;
typedef ShelfRepository = EntityRepository<Shelf>;
typedef CareEventRepository = EntityRepository<CareEvent>;
typedef CareScheduleRepository = EntityRepository<CareSchedule>;
typedef FertilizerTypeRepository = EntityRepository<FertilizerType>;

/// Cài đặt của người dùng (một bản ghi duy nhất).
abstract interface class SettingsRepository {
  /// Phát cài đặt mặc định nếu người dùng chưa lưu lần nào.
  Stream<UserSettings> watch();
  Future<void> save(UserSettings settings);
}

/// Dự báo và lời khuyên thời tiết theo thành phố (dữ liệu dùng chung, chỉ đọc).
abstract interface class WeatherRepository {
  /// Phát null khi thành phố chưa có dữ liệu thời tiết.
  Stream<WeatherSnapshot?> watch(City city);
}

/// Thông báo đẩy cho bản tin hằng ngày (FR4.1, FR4.5).
abstract interface class NotificationService {
  /// Đã được phép gửi thông báo chưa; null khi chưa hỏi người dùng.
  Future<bool?> permissionGranted();

  /// Hỏi quyền rồi đăng ký thiết bị nhận bản tin; trả về đã được phép hay chưa.
  Future<bool> enable();

  /// Phát mỗi khi người dùng chạm vào thông báo bản tin.
  Stream<void> get digestOpened;
}

/// Mọi kho dữ liệu của một người dùng đã đăng nhập.
class Repositories {
  const Repositories({
    required this.plants,
    required this.spaces,
    required this.shelves,
    required this.careEvents,
    required this.schedules,
    required this.fertilizerTypes,
    required this.photos,
    required this.settings,
    required this.weather,
    required this.notifications,
  });

  final PlantRepository plants;
  final SpaceRepository spaces;
  final ShelfRepository shelves;
  final CareEventRepository careEvents;
  final CareScheduleRepository schedules;
  final FertilizerTypeRepository fertilizerTypes;
  final PhotoRepository photos;
  final SettingsRepository settings;
  final WeatherRepository weather;
  final NotificationService notifications;
}

/// Đăng nhập. Giai đoạn 1 dùng đăng nhập ẩn danh, liên kết Apple/Google sau (K6).
abstract interface class AuthRepository {
  String? get currentUserId;
  bool get isAnonymous;

  /// Cách nhận ra tài khoản: email hoặc số điện thoại; null khi ẩn danh.
  String? get accountLabel;

  /// Trả về ID người dùng; đăng nhập ẩn danh nếu chưa đăng nhập ("Bỏ qua").
  Future<String> ensureSignedIn();

  /// Đăng nhập tài khoản email đã có. Đang ẩn danh thì chuyển sang tài khoản đó
  /// (dữ liệu ẩn danh không gộp vào).
  Future<String> signInWithEmail(String email, String password);

  /// Tạo tài khoản email. Đang ẩn danh thì nối vào tài khoản ẩn danh, giữ dữ liệu.
  Future<String> createAccountWithEmail(String email, String password);

  Future<void> sendPasswordReset(String email);

  /// Đang ẩn danh thì nối vào; tài khoản Google đã có dữ liệu thì chuyển sang nó.
  /// Ném [AuthFailure] với mã `cancelled` khi người dùng đóng bảng chọn.
  Future<String> signInWithGoogle();

  /// Gửi mã SMS. Trả về mã phiên để xác nhận, hoặc null khi máy tự xác minh
  /// xong (Android) và đã đăng nhập.
  Future<String?> sendPhoneCode(String phoneNumber);

  /// Xác nhận mã SMS của phiên [verificationId]. Nối vào tài khoản ẩn danh nếu có.
  Future<String> confirmPhoneCode(String verificationId, String code);

  Future<void> signOut();
}

/// Lỗi đăng nhập, lời nhắn đã viết cho người dùng.
class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);

  /// Mã ngắn để code xử lý, ví dụ `cancelled`, `wrong-password`.
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Một nơi lưu dữ liệu hoàn chỉnh: Firebase, hoặc bộ nhớ khi chưa cấu hình.
abstract interface class Backend {
  /// Tên hiển thị trong mục chẩn đoán, ví dụ "Firebase (dev)".
  String get label;
  AuthRepository get auth;
  Repositories repositoriesFor(String userId);
}
