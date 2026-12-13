import 'package:equatable/equatable.dart';

/// Điểm trên sơ đồ, toạ độ chuẩn hoá: 0 là mép trái/trên, 1 là mép phải/dưới.
/// Không phụ thuộc kích thước màn hình (quyết định chung số 5).
class NormalizedPoint extends Equatable {
  const NormalizedPoint(this.x, this.y)
      : assert(x >= 0 && x <= 1, 'x phải trong [0, 1]'),
        assert(y >= 0 && y <= 1, 'y phải trong [0, 1]');

  final double x;
  final double y;

  @override
  List<Object?> get props => [x, y];
}

/// Hình chữ nhật trên sơ đồ, toạ độ chuẩn hoá.
class NormalizedRect extends Equatable {
  const NormalizedRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  })  : assert(left >= 0 && top >= 0, 'góc trên trái phải trong khung'),
        assert(width > 0 && height > 0, 'kích thước phải dương'),
        assert(left + width <= 1 + 1e-9 && top + height <= 1 + 1e-9,
            'hình phải nằm trong khung');

  /// Toàn bộ khung sơ đồ.
  static const full = NormalizedRect(left: 0, top: 0, width: 1, height: 1);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get area => width * height;

  /// Điểm nằm trên cạnh được tính là ở trong.
  bool contains(NormalizedPoint p) =>
      p.x >= left && p.x <= right && p.y >= top && p.y <= bottom;

  @override
  List<Object?> get props => [left, top, width, height];
}
