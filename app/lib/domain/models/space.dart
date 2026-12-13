import 'package:equatable/equatable.dart';

import 'geometry.dart';

/// Điều kiện của một vùng; quyết định lời khuyên thời tiết (PRD FR2.2).
enum ZoneCondition { covered, rainExposed, indoor }

/// Vùng điều kiện vẽ trên sơ đồ của một không gian.
class Zone extends Equatable {
  const Zone({
    required this.id,
    required this.name,
    required this.condition,
    required this.rect,
  });

  final String id;
  final String name;
  final ZoneCondition condition;
  final NormalizedRect rect;

  @override
  List<Object?> get props => [id, name, condition, rect];
}

/// Tỷ lệ khung sơ đồ (rộng / cao). Giai đoạn 1 chỉ có ba dạng chữ nhật.
enum SpaceShape {
  wide('Ngang dài', 2.0),
  square('Gần vuông', 4 / 3),
  tall('Dọc dài', 0.75);

  const SpaceShape(this.label, this.aspectRatio);

  final String label;
  final double aspectRatio;
}

String conditionLabel(ZoneCondition c) => switch (c) {
      ZoneCondition.covered => 'Mái che',
      ZoneCondition.rainExposed => 'Hứng mưa',
      ZoneCondition.indoor => 'Trong nhà',
    };

/// Không gian vật lý (ban công, phòng, nhà lưới), có một sơ đồ 2D riêng.
///
/// Phần sơ đồ không nằm trong vùng nào mang [defaultCondition]
/// (luồng H1: "phần còn lại tự thành vùng hứng mưa").
class Space extends Equatable {
  const Space({
    required this.id,
    required this.name,
    required this.defaultCondition,
    this.zones = const [],
    this.shape = SpaceShape.square,
  });

  final String id;
  final String name;
  final ZoneCondition defaultCondition;
  final List<Zone> zones;
  final SpaceShape shape;

  Space copyWith({
    String? name,
    ZoneCondition? defaultCondition,
    List<Zone>? zones,
    SpaceShape? shape,
  }) =>
      Space(
        id: id,
        name: name ?? this.name,
        defaultCondition: defaultCondition ?? this.defaultCondition,
        zones: zones ?? this.zones,
        shape: shape ?? this.shape,
      );

  @override
  List<Object?> get props => [id, name, defaultCondition, zones, shape];
}

/// Kệ nhiều tầng đặt trên sơ đồ. Mọi tầng thừa kế vùng tại vị trí của kệ
/// (K7: kệ 2–3 tầng, không có đèn riêng từng tầng).
class Shelf extends Equatable {
  const Shelf({
    required this.id,
    required this.spaceId,
    required this.name,
    required this.position,
    required this.tierCount,
  }) : assert(tierCount >= 1, 'kệ phải có ít nhất 1 tầng');

  final String id;
  final String spaceId;
  final String name;
  final NormalizedPoint position;
  final int tierCount;

  Shelf copyWith({String? name, NormalizedPoint? position, int? tierCount}) => Shelf(
        id: id,
        spaceId: spaceId,
        name: name ?? this.name,
        position: position ?? this.position,
        tierCount: tierCount ?? this.tierCount,
      );

  @override
  List<Object?> get props => [id, spaceId, name, position, tierCount];
}
