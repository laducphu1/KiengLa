import 'package:equatable/equatable.dart';

import '../models/care.dart';
import '../models/plant.dart';
import 'dates.dart';

/// Một việc theo lịch đã đến hạn hoặc quá hạn cho một cây.
class DueTask extends Equatable {
  const DueTask({
    required this.plantId,
    required this.taskType,
    required this.dueDate,
    required this.daysOverdue,
    required this.lastDoneAt,
  });

  final String plantId;
  final CareTaskType taskType;
  final DateTime dueDate;

  /// 0 = đến hạn hôm nay; lớn hơn 0 = đã quá hạn bấy nhiêu ngày.
  final int daysOverdue;

  /// Null nếu chưa từng làm.
  final DateTime? lastDoneAt;

  @override
  List<Object?> get props =>
      [plantId, taskType, dueDate, daysOverdue, lastDoneAt];
}

/// Chu kỳ của một cây lấy từ đâu.
enum IntervalSource { plant, zone, defaults }

/// Trạng thái một loại việc theo lịch của một cây.
class PlantCareStatus extends Equatable {
  const PlantCareStatus({
    required this.plantId,
    required this.taskType,
    required this.intervalDays,
    required this.source,
    required this.lastDoneAt,
    required this.nextDue,
    required this.daysOverdue,
  });

  final String plantId;
  final CareTaskType taskType;
  final int intervalDays;
  final IntervalSource source;
  final DateTime? lastDoneAt;
  final DateTime nextDue;

  /// Âm khi chưa đến hạn; 0 = hôm nay; dương = đã quá hạn bấy nhiêu ngày.
  final int daysOverdue;

  bool get isDue => daysOverdue >= 0;
  bool get isOverdue => daysOverdue > 0;

  DueTask toDueTask() => DueTask(
        plantId: plantId,
        taskType: taskType,
        dueDate: nextDue,
        daysOverdue: daysOverdue,
        lastDoneAt: lastDoneAt,
      );

  @override
  List<Object?> get props =>
      [plantId, taskType, intervalDays, source, lastDoneAt, nextDue, daysOverdue];
}

/// Tính việc theo lịch chu kỳ (PRD FR3.5). Thứ tự ưu tiên của chu kỳ:
/// lịch riêng của cây, rồi lịch của vùng, rồi mặc định của người dùng.
/// Chỉ bón phân có mặc định (14 ngày); các loại việc khác chỉ tính khi có lịch.
class DueCalculator {
  const DueCalculator({this.defaultFertilizeIntervalDays = 14});

  final int defaultFertilizeIntervalDays;

  /// Trạng thái của mọi cây còn sống có lịch cho [taskType], theo ID cây.
  Map<String, PlantCareStatus> statuses({
    required CareTaskType taskType,
    required Iterable<Plant> plants,
    required Iterable<CareEvent> events,
    required Iterable<CareSchedule> schedules,
    required String? Function(Plant plant) zoneIdOf,
    required DateTime today,
  }) {
    final byPlant = <String, int>{};
    final byZone = <String, int>{};
    for (final s in schedules) {
      if (s.taskType != taskType) continue;
      switch (s.target) {
        case PlantTarget(:final plantId):
          byPlant[plantId] = s.intervalDays;
        case ZoneTarget(:final zoneId):
          byZone[zoneId] = s.intervalDays;
      }
    }

    final lastDone = <String, DateTime>{};
    for (final e in events) {
      if (e.type != taskType) continue;
      for (final id in e.plantIds) {
        final prev = lastDone[id];
        if (prev == null || e.occurredAt.isAfter(prev)) {
          lastDone[id] = e.occurredAt;
        }
      }
    }

    final todayDate = dateOnly(today);
    final result = <String, PlantCareStatus>{};
    for (final plant in plants) {
      if (!plant.isAlive) continue;
      final zoneId = zoneIdOf(plant);
      final int interval;
      final IntervalSource source;
      if (byPlant[plant.id] case final days?) {
        (interval, source) = (days, IntervalSource.plant);
      } else if (zoneId != null && byZone[zoneId] != null) {
        (interval, source) = (byZone[zoneId]!, IntervalSource.zone);
      } else if (taskType == CareTaskType.fertilize) {
        (interval, source) = (defaultFertilizeIntervalDays, IntervalSource.defaults);
      } else {
        continue;
      }

      final last = lastDone[plant.id];
      // Chưa từng làm: coi như đến hạn hôm nay để người dùng bắt đầu chu kỳ.
      final due = last == null
          ? todayDate
          : dateOnly(last).add(Duration(days: interval));
      result[plant.id] = PlantCareStatus(
        plantId: plant.id,
        taskType: taskType,
        intervalDays: interval,
        source: source,
        lastDoneAt: last,
        nextDue: dateOnly(due),
        daysOverdue: daysBetween(due, todayDate),
      );
    }
    return result;
  }

  /// Việc đã đến hạn hoặc quá hạn, quá hạn lâu nhất trước.
  List<DueTask> dueTasks({
    required CareTaskType taskType,
    required Iterable<Plant> plants,
    required Iterable<CareEvent> events,
    required Iterable<CareSchedule> schedules,
    required String? Function(Plant plant) zoneIdOf,
    required DateTime today,
  }) {
    final all = statuses(
      taskType: taskType,
      plants: plants,
      events: events,
      schedules: schedules,
      zoneIdOf: zoneIdOf,
      today: today,
    );
    return [
      for (final s in all.values)
        if (s.isDue) s.toDueTask(),
    ]..sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));
  }
}
