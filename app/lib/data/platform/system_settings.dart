import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('kiengla/system');

/// Mở trang cài đặt của ứng dụng trong Cài đặt điện thoại (bật lại thông báo
/// sau khi đã từ chối: ứng dụng không tự hỏi lại được). Trả về false khi
/// không mở được, ví dụ trong test hoặc nền tảng chưa hỗ trợ.
Future<bool> openPhoneSettings() async {
  try {
    return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException catch (e) {
    debugPrint('Không mở được Cài đặt điện thoại: $e');
    return false;
  }
}
