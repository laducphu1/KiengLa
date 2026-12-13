import 'dart:async';

import '../../domain/logic/ids.dart';
import '../../domain/models/care.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/models/weather.dart';
import '../../domain/repositories/repositories.dart';
import '../photos/photo_repositories.dart';

/// Kho trong bộ nhớ: dùng trong test và khi chạy bản dev chưa cấu hình Firebase.
/// Dữ liệu mất khi tắt ứng dụng.
class InMemoryRepository<T> implements EntityRepository<T> {
  InMemoryRepository(this._idOf, [Iterable<T> seed = const []]) {
    for (final e in seed) {
      _items[_idOf(e)] = e;
    }
  }

  final String Function(T) _idOf;
  final Map<String, T> _items = {};
  final _changes = StreamController<List<T>>.broadcast();

  List<T> get _snapshot => List.unmodifiable(_items.values);

  @override
  Stream<List<T>> watchAll() async* {
    yield _snapshot;
    yield* _changes.stream;
  }

  @override
  Future<void> save(T entity) async {
    _items[_idOf(entity)] = entity;
    _changes.add(_snapshot);
  }

  @override
  Future<void> delete(String id) async {
    if (_items.remove(id) != null) _changes.add(_snapshot);
  }
}

class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this._value = const UserSettings()]);

  UserSettings _value;
  final _changes = StreamController<UserSettings>.broadcast();

  @override
  Stream<UserSettings> watch() async* {
    yield _value;
    yield* _changes.stream;
  }

  @override
  Future<void> save(UserSettings settings) async {
    _value = settings;
    _changes.add(settings);
  }
}

/// Thời tiết trong bộ nhớ: test và bản dev đặt dữ liệu mẫu bằng [set].
class InMemoryWeatherRepository implements WeatherRepository {
  final Map<City, WeatherSnapshot?> _values = {};
  final _changes = StreamController<City>.broadcast();

  void set(City city, WeatherSnapshot? value) {
    _values[city] = value;
    _changes.add(city);
  }

  @override
  Stream<WeatherSnapshot?> watch(City city) async* {
    yield _values[city];
    yield* _changes.stream.where((c) => c == city).map((c) => _values[c]);
  }
}

/// Thông báo giả: không có Firebase Messaging khi chạy trong bộ nhớ.
class FakeNotificationService implements NotificationService {
  bool? granted;
  int enableCalls = 0;
  final _opened = StreamController<void>.broadcast();

  /// Giả lập người dùng chạm vào thông báo bản tin.
  void open() => _opened.add(null);

  @override
  Future<bool?> permissionGranted() async => granted;

  @override
  Future<bool> enable() async {
    enableCalls++;
    return granted ??= true;
  }

  @override
  Stream<void> get digestOpened => _opened.stream;
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.failWith});

  /// Đặt để giả lập đăng nhập thất bại (ví dụ mất mạng lần mở đầu).
  Object? failWith;
  String? _uid;

  @override
  String? get currentUserId => _uid;

  @override
  bool get isAnonymous => true;

  @override
  Future<String> ensureSignedIn() async {
    if (failWith != null) throw failWith!;
    return _uid ??= 'local-${newId()}';
  }
}

class InMemoryBackend implements Backend {
  InMemoryBackend({FakeAuthRepository? auth, this.initialSettings = const UserSettings()})
      : auth = auth ?? FakeAuthRepository();

  /// Dùng chung cho mọi người dùng, như tài liệu weather/{thành phố}.
  final weather = InMemoryWeatherRepository();
  final notifications = FakeNotificationService();

  /// Cài đặt ban đầu của mỗi người dùng; test đặt `onboardingDone: true` để
  /// bỏ qua màn thiết lập lần đầu.
  final UserSettings initialSettings;

  @override
  final FakeAuthRepository auth;

  @override
  String get label => 'Bộ nhớ tạm (chưa cấu hình Firebase)';

  final Map<String, Repositories> _byUser = {};

  @override
  Repositories repositoriesFor(String userId) =>
      _byUser.putIfAbsent(
        userId,
        () => Repositories(
          plants: InMemoryRepository<Plant>((e) => e.id),
          spaces: InMemoryRepository<Space>((e) => e.id),
          shelves: InMemoryRepository<Shelf>((e) => e.id),
          careEvents: InMemoryRepository<CareEvent>((e) => e.id),
          schedules: InMemoryRepository<CareSchedule>((e) => e.id),
          fertilizerTypes: InMemoryRepository<FertilizerType>((e) => e.id),
          photos: InMemoryPhotoRepository(userId),
          settings: InMemorySettingsRepository(initialSettings),
          weather: weather,
          notifications: notifications,
        ),
      );
}
