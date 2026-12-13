import 'package:equatable/equatable.dart';

/// Loại việc chăm sóc tối thiểu (PRD FR3.1). [check] là việc kiểm tra do
/// lời khuyên thời tiết đưa ra (M4), ví dụ "kiểm tra lỗ thoát".
enum CareTaskType { water, fertilize, spray, repot, check, note }

/// Bản ghi đến từ đâu: người dùng tự ghi, hay xác nhận một việc trong bản tin.
enum CareEventSource { manual, digest }

/// Một lần chăm sóc. Một lần chạm "Xong" theo vùng tạo MỘT bản ghi chứa danh
/// sách ID các cây trong vùng lúc đó (quyết định chung số 7).
class CareEvent extends Equatable {
  const CareEvent({
    required this.id,
    required this.type,
    required this.occurredAt,
    required this.plantIds,
    this.fertilizerTypeId,
    this.note,
    this.source = CareEventSource.manual,
    this.ruleId,
  });

  final String id;
  final CareTaskType type;
  final DateTime occurredAt;
  final List<String> plantIds;
  final String? fertilizerTypeId;
  final String? note;
  final CareEventSource source;

  /// Quy tắc thời tiết đã đưa ra việc này, để đo bản tin có được làm theo không.
  final String? ruleId;

  bool involves(String plantId) => plantIds.contains(plantId);

  @override
  List<Object?> get props =>
      [id, type, occurredAt, plantIds, fertilizerTypeId, note, source, ruleId];
}

/// Áp lịch chu kỳ cho một cây hoặc cho cả một vùng.
sealed class ScheduleTarget extends Equatable {
  const ScheduleTarget();
}

class PlantTarget extends ScheduleTarget {
  const PlantTarget(this.plantId);

  final String plantId;

  @override
  List<Object?> get props => [plantId];
}

class ZoneTarget extends ScheduleTarget {
  const ZoneTarget(this.zoneId);

  final String zoneId;

  @override
  List<Object?> get props => [zoneId];
}

/// Lịch chu kỳ, ví dụ bón phân 14 ngày/lần (PRD FR3.5).
class CareSchedule extends Equatable {
  const CareSchedule({
    required this.id,
    required this.taskType,
    required this.intervalDays,
    required this.target,
  }) : assert(intervalDays > 0, 'chu kỳ phải dương');

  final String id;
  final CareTaskType taskType;
  final int intervalDays;
  final ScheduleTarget target;

  @override
  List<Object?> get props => [id, taskType, intervalDays, target];
}

/// Loại phân do người dùng tự tạo (PRD FR3.4).
class FertilizerType extends Equatable {
  const FertilizerType({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
