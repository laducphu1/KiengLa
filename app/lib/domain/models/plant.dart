import 'package:equatable/equatable.dart';

import 'geometry.dart';

enum PlantStatus { alive, dead, givenAway }

/// Vị trí của cây: chưa đặt, trên sơ đồ, hoặc trên một tầng của kệ.
sealed class PlantPlacement extends Equatable {
  const PlantPlacement();
}

class Unplaced extends PlantPlacement {
  const Unplaced();

  @override
  List<Object?> get props => const [];
}

class OnMap extends PlantPlacement {
  const OnMap({required this.spaceId, required this.point});

  final String spaceId;
  final NormalizedPoint point;

  @override
  List<Object?> get props => [spaceId, point];
}

class OnShelf extends PlantPlacement {
  const OnShelf({
    required this.shelfId,
    required this.tier,
    required this.order,
  }) : assert(tier >= 0 && order >= 0);

  final String shelfId;

  /// Tầng, đếm từ 0 (tầng dưới cùng).
  final int tier;

  /// Thứ tự từ trái sang phải trên tầng.
  final int order;

  @override
  List<Object?> get props => [shelfId, tier, order];
}

/// Hồ sơ cây. Ba trường bắt buộc: ảnh, tên dòng, ngày mua (PRD FR1.1).
/// [photoPath] có thể null trong lúc ảnh còn chờ tải lên.
class Plant extends Equatable {
  const Plant({
    required this.id,
    required this.code,
    required this.cultivarName,
    required this.purchaseDate,
    this.photoPath,
    this.status = PlantStatus.alive,
    this.placement = const Unplaced(),
    this.seller,
    this.priceVnd,
    this.scientificName,
    this.notes,
  });

  final String id;

  /// Mã ID hiển thị cho người dùng, ví dụ KL-0007 (FR1.5).
  final String code;

  /// Tên dòng gõ tự do, theo cách người bán gọi (FR1.3).
  final String cultivarName;

  /// Chỉ dùng phần ngày.
  final DateTime purchaseDate;

  final String? photoPath;
  final PlantStatus status;
  final PlantPlacement placement;
  final String? seller;
  final int? priceVnd;
  final String? scientificName;
  final String? notes;

  bool get isAlive => status == PlantStatus.alive;

  Plant copyWith({
    String? cultivarName,
    DateTime? purchaseDate,
    String? photoPath,
    PlantStatus? status,
    PlantPlacement? placement,
    String? seller,
    int? priceVnd,
    String? scientificName,
    String? notes,
  }) =>
      Plant(
        id: id,
        code: code,
        cultivarName: cultivarName ?? this.cultivarName,
        purchaseDate: purchaseDate ?? this.purchaseDate,
        photoPath: photoPath ?? this.photoPath,
        status: status ?? this.status,
        placement: placement ?? this.placement,
        seller: seller ?? this.seller,
        priceVnd: priceVnd ?? this.priceVnd,
        scientificName: scientificName ?? this.scientificName,
        notes: notes ?? this.notes,
      );

  @override
  List<Object?> get props => [
        id,
        code,
        cultivarName,
        purchaseDate,
        photoPath,
        status,
        placement,
        seller,
        priceVnd,
        scientificName,
        notes,
      ];
}
