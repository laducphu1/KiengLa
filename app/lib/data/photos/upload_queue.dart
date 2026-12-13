import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Tải một tệp trên máy lên đường dẫn lưu trữ. Ném lỗi nếu thất bại.
typedef Uploader = Future<void> Function(String storagePath, File localFile);

/// Hàng đợi tải ảnh lên, giữ được qua các lần tắt mở ứng dụng.
///
/// Firebase Storage không tự xếp hàng khi mất mạng (khác Firestore), nên ảnh
/// được ghi ra máy trước, đường dẫn được ghi vào [stateFile], rồi tải lên lần
/// lượt. Thất bại thì thử lại sau, thời gian chờ tăng dần đến [maxBackoff].
class UploadQueue {
  UploadQueue({
    required this.stateFile,
    required this.localFileOf,
    required this.upload,
    this.initialBackoff = const Duration(seconds: 5),
    this.maxBackoff = const Duration(minutes: 5),
    this.autoRetry = true,
    this.drainOnEnqueue = true,
  });

  final File stateFile;
  final File Function(String storagePath) localFileOf;
  final Uploader upload;
  final Duration initialBackoff;
  final Duration maxBackoff;

  /// Tắt trong test để không có hẹn giờ chạy ngầm.
  final bool autoRetry;

  /// Tắt trong test để tự gọi [drain] đúng lúc cần.
  final bool drainOnEnqueue;

  final List<String> _pending = [];
  final _count = StreamController<int>.broadcast();
  Future<void>? _loading;
  Future<void>? _inFlight;
  Duration? _backoff;
  Timer? _retry;

  List<String> get pending => List.unmodifiable(_pending);

  Stream<int> watchCount() async* {
    await _ensureLoaded();
    yield _pending.length;
    yield* _count.stream;
  }

  Future<void> _ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    if (await stateFile.exists()) {
      try {
        final list = jsonDecode(await stateFile.readAsString()) as List;
        _pending.addAll(list.cast<String>());
      } on FormatException {
        // Tệp trạng thái hỏng: bỏ qua, ảnh vẫn còn trên máy.
      }
    }
  }

  Future<void> _persist() async {
    await stateFile.parent.create(recursive: true);
    await stateFile.writeAsString(jsonEncode(_pending));
    _count.add(_pending.length);
  }

  /// Bắt đầu tải những gì còn tồn từ lần trước.
  Future<void> start() async {
    await _ensureLoaded();
    unawaited(drain());
  }

  Future<void> enqueue(Iterable<String> storagePaths) async {
    await _ensureLoaded();
    for (final p in storagePaths) {
      if (!_pending.contains(p)) _pending.add(p);
    }
    await _persist();
    _backoff = null;
    if (drainOnEnqueue) unawaited(drain());
  }

  Future<void> remove(Iterable<String> storagePaths) async {
    await _ensureLoaded();
    _pending.removeWhere(storagePaths.contains);
    await _persist();
  }

  /// Tải lần lượt; dừng ở lỗi đầu tiên và hẹn thử lại. Gọi khi đang tải thì
  /// nhận lại chính lượt đang chạy, không mở lượt thứ hai.
  Future<void> drain() =>
      _inFlight ??= _drain().whenComplete(() => _inFlight = null);

  Future<void> _drain() async {
    await _ensureLoaded();
    _retry?.cancel();
    while (_pending.isNotEmpty) {
      final path = _pending.first;
      final file = localFileOf(path);
      if (await file.exists()) {
        try {
          await upload(path, file);
        } catch (_) {
          _scheduleRetry();
          return;
        }
      }
      // Đã tải xong, hoặc tệp đã bị xoá trên máy: bỏ khỏi hàng đợi.
      _pending.remove(path);
      await _persist();
    }
    _backoff = null;
  }

  void _scheduleRetry() {
    final next = _backoff == null ? initialBackoff : _backoff! * 2;
    _backoff = next > maxBackoff ? maxBackoff : next;
    if (autoRetry) _retry = Timer(_backoff!, () => unawaited(drain()));
  }

  void dispose() {
    _retry?.cancel();
    _count.close();
  }
}
