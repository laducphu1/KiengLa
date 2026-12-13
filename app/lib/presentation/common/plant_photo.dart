import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/repositories.dart';

/// Bộ nhớ đệm ảnh đã đọc, theo đường dẫn. Đường dẫn đổi mỗi lần đổi ảnh nên
/// không cần xoá thủ công; giữ tối đa [_capacity] ảnh dùng gần nhất.
class _PhotoCache {
  static const _capacity = 300;
  static final _items = <String, Uint8List>{}; // giữ thứ tự chèn

  static Uint8List? get(String key) {
    final v = _items.remove(key);
    if (v != null) _items[key] = v; // đưa lên mới nhất
    return v;
  }

  static void put(String key, Uint8List bytes) {
    _items[key] = bytes;
    if (_items.length > _capacity) _items.remove(_items.keys.first);
  }
}

/// Ảnh của cây; hiện biểu tượng lá khi chưa có ảnh hoặc chưa tải được.
class PlantPhoto extends StatefulWidget {
  const PlantPhoto({
    super.key,
    required this.photoPath,
    this.size = PhotoSize.thumb,
    this.fit = BoxFit.cover,
  });

  final String? photoPath;
  final PhotoSize size;
  final BoxFit fit;

  @override
  State<PlantPhoto> createState() => _PlantPhotoState();
}

class _PlantPhotoState extends State<PlantPhoto> {
  Future<Uint8List?>? _future;

  String? get _key =>
      widget.photoPath == null ? null : '${widget.size.name}:${widget.photoPath}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  @override
  void didUpdateWidget(PlantPhoto old) {
    super.didUpdateWidget(old);
    if (old.photoPath != widget.photoPath || old.size != widget.size) {
      _future = _load();
    }
  }

  Future<Uint8List?> _load() async {
    final path = widget.photoPath;
    final key = _key;
    if (path == null || key == null) return null;
    final cached = _PhotoCache.get(key);
    if (cached != null) return cached;
    final bytes =
        await context.read<Repositories>().photos.loadPhoto(path, widget.size);
    if (bytes != null) _PhotoCache.put(key, bytes);
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    final key = _key;
    final cached = key == null ? null : _PhotoCache.get(key);
    if (cached != null) return _image(cached);
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        final bytes = snap.data;
        return bytes == null ? const _Placeholder() : _image(bytes);
      },
    );
  }

  Widget _image(Uint8List bytes) => Image.memory(
        bytes,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _Placeholder(),
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: Icon(Icons.eco_outlined,
              color: Theme.of(context).colorScheme.outline),
        ),
      );
}
