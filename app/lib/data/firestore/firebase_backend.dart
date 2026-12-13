import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models/care.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/models/weather.dart';
import '../../domain/repositories/repositories.dart';
import '../mappers/mappers.dart';
import '../notifications/firebase_notifications.dart';
import '../photos/photo_repositories.dart';

/// Báo lỗi ghi chạy nền (ví dụ bị quy tắc bảo mật từ chối). Sau này nối vào
/// Crashlytics; hiện chỉ in ra log.
typedef WriteErrorHandler = void Function(Object error, StackTrace stack);

void _logWriteError(Object error, StackTrace stack) =>
    debugPrint('Lỗi ghi Firestore: $error\n$stack');

/// Kho Firestore cho một bộ sưu tập con dưới users/{uid}/.
class FirestoreRepository<T> implements EntityRepository<T> {
  FirestoreRepository({
    required CollectionReference<Map<String, dynamic>> collection,
    required String Function(T) idOf,
    required Json Function(T) toJson,
    required T Function(String id, Json json) fromJson,
    WriteErrorHandler onWriteError = _logWriteError,
  })  : _collection = collection,
        _idOf = idOf,
        _toJson = toJson,
        _fromJson = fromJson,
        _onWriteError = onWriteError;

  final CollectionReference<Map<String, dynamic>> _collection;
  final String Function(T) _idOf;
  final Json Function(T) _toJson;
  final T Function(String id, Json json) _fromJson;
  final WriteErrorHandler _onWriteError;

  @override
  Stream<List<T>> watchAll() => _collection.snapshots().map((snap) => [
        for (final doc in snap.docs) _fromJson(doc.id, doc.data()),
      ]);

  /// Không chờ máy chủ xác nhận: khi mất mạng, Future của `set` chỉ xong lúc
  /// có mạng lại, nhưng bản ghi đã nằm trong bộ nhớ đệm và hiện ngay trên màn hình.
  @override
  Future<void> save(T entity) async {
    unawaited(_collection
        .doc(_idOf(entity))
        .set(_toJson(entity))
        .catchError(_onWriteError));
  }

  @override
  Future<void> delete(String id) async {
    unawaited(_collection.doc(id).delete().catchError(_onWriteError));
  }
}

/// Cài đặt nằm ngay ở tài liệu users/{uid}.
class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository(this._doc, {WriteErrorHandler onWriteError = _logWriteError})
      : _onWriteError = onWriteError;

  final DocumentReference<Map<String, dynamic>> _doc;
  final WriteErrorHandler _onWriteError;

  @override
  Stream<UserSettings> watch() =>
      _doc.snapshots().map((snap) => settingsFromJson(snap.data()));

  @override
  Future<void> save(UserSettings settings) async {
    unawaited(_doc
        .set(settingsToJson(settings), SetOptions(merge: true))
        .catchError(_onWriteError));
  }
}

/// Tài liệu weather/{thành phố} do Cloud Functions ghi mỗi 3 giờ.
class FirestoreWeatherRepository implements WeatherRepository {
  FirestoreWeatherRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<WeatherSnapshot?> watch(City city) => _db
      .collection('weather')
      .doc(city.name)
      .snapshots()
      .map((snap) => weatherFromJson(snap.data()));
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? true;

  /// Lần mở đầu tiên cần mạng để tạo tài khoản ẩn danh; những lần sau Firebase
  /// giữ phiên trên máy nên chạy được khi mất mạng.
  @override
  Future<String> ensureSignedIn() async {
    final existing = _auth.currentUser;
    if (existing != null) return existing.uid;
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }
}

/// Cấu trúc dữ liệu: users/{uid}/{plants|spaces|shelves|careEvents|schedules|fertilizerTypes}/{id}.
class FirebaseBackend implements Backend {
  FirebaseBackend({
    required this.label,
    required this.photosRoot,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        auth = FirebaseAuthRepository(auth ?? FirebaseAuth.instance);

  final FirebaseFirestore _db;
  late final _weather = FirestoreWeatherRepository(_db);

  /// Thư mục trên máy chứa ảnh và hàng đợi tải lên.
  final Directory photosRoot;

  @override
  final String label;

  @override
  final FirebaseAuthRepository auth;

  @override
  Repositories repositoriesFor(String userId) {
    final user = _db.collection('users').doc(userId);
    FirestoreRepository<T> repo<T>(
      String name,
      String Function(T) idOf,
      Json Function(T) toJson,
      T Function(String, Json) fromJson,
    ) =>
        FirestoreRepository<T>(
          collection: user.collection(name),
          idOf: idOf,
          toJson: toJson,
          fromJson: fromJson,
        );

    return Repositories(
      plants: repo<Plant>('plants', (e) => e.id, plantToJson, plantFromJson),
      spaces: repo<Space>('spaces', (e) => e.id, spaceToJson, spaceFromJson),
      shelves: repo<Shelf>('shelves', (e) => e.id, shelfToJson, shelfFromJson),
      careEvents: repo<CareEvent>(
          'careEvents', (e) => e.id, careEventToJson, careEventFromJson),
      schedules: repo<CareSchedule>(
          'schedules', (e) => e.id, scheduleToJson, scheduleFromJson),
      fertilizerTypes: repo<FertilizerType>('fertilizerTypes', (e) => e.id,
          fertilizerTypeToJson, fertilizerTypeFromJson),
      photos: FirebasePhotoRepository(userId: userId, localRoot: photosRoot),
      settings: FirestoreSettingsRepository(user),
      weather: _weather,
      notifications: FirebaseNotificationService(user: user),
    );
  }
}
