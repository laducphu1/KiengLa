import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../domain/repositories/repositories.dart';

/// Thông báo bản tin qua Firebase Cloud Messaging (APNs trên iOS).
///
/// Mã cài đặt (FID) lưu ở users/{uid}/devices/{FID}; Cloud Functions gửi tới
/// mọi thiết bị của người dùng và tự xoá mã không còn dùng được.
class FirebaseNotificationService implements NotificationService {
  FirebaseNotificationService({
    required DocumentReference<Map<String, dynamic>> user,
    FirebaseMessaging? messaging,
  })  : _user = user,
        _messaging = messaging ?? FirebaseMessaging.instance {
    FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
    // Ứng dụng đã tắt hẳn rồi mở lại từ thông báo.
    unawaited(_messaging.getInitialMessage().then((m) {
      if (m != null) _onOpened(m);
    }));
    // Đã được phép từ trước: đăng ký lại mỗi lần mở, phòng mã thiết bị đổi.
    unawaited(permissionGranted().then((ok) {
      if (ok == true) unawaited(_register());
    }));
  }

  final DocumentReference<Map<String, dynamic>> _user;
  final FirebaseMessaging _messaging;
  final _opened = StreamController<void>.broadcast();
  StreamSubscription<String>? _registered;

  void _onOpened(RemoteMessage m) {
    if (m.data['route'] == 'today') _opened.add(null);
  }

  @override
  Stream<void> get digestOpened => _opened.stream;

  @override
  Future<bool?> permissionGranted() async {
    final s = await _messaging.getNotificationSettings();
    return switch (s.authorizationStatus) {
      AuthorizationStatus.authorized || AuthorizationStatus.provisional => true,
      AuthorizationStatus.denied || AuthorizationStatus.deniedPermanently => false,
      AuthorizationStatus.notDetermined => null,
    };
  }

  @override
  Future<bool> enable() async {
    final s = await _messaging.requestPermission();
    final ok = s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
    if (ok) await _register();
    return ok;
  }

  /// Đăng ký với FCM; mã cài đặt (FID) đến qua [FirebaseMessaging.onRegistered].
  Future<void> _register() async {
    _registered ??= _messaging.onRegistered.listen(_save);
    try {
      await _messaging.register();
    } catch (e) {
      // Ví dụ: simulator iOS chưa có APNs, hoặc thiếu cấu hình Push Notifications.
      debugPrint('Không đăng ký được thông báo: $e');
    }
  }

  Future<void> _save(String fid) => _user.collection('devices').doc(fid).set({
        'fid': fid,
        'platform': Platform.operatingSystem,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
