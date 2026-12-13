import 'package:equatable/equatable.dart';

import '../models/care.dart';
import '../models/plant.dart';
import '../models/space.dart';
import '../models/weather.dart';
import 'dates.dart';
import 'due_calculator.dart';
import 'location_resolver.dart';

/// Tên hiển thị của từng loại việc.
String careTaskLabel(CareTaskType t) => switch (t) {
      CareTaskType.water => 'Tưới',
      CareTaskType.fertilize => 'Bón phân',
      CareTaskType.spray => 'Phun thuốc',
      CareTaskType.repot => 'Thay chậu',
      CareTaskType.check => 'Kiểm tra',
      CareTaskType.note => 'Ghi chú',
    };

/// ID cố định cho lịch của một đích: đặt lại chu kỳ chỉ ghi đè bản cũ, nên
/// chỉnh nhiều lần khi mất mạng không sinh lịch trùng.
String scheduleIdFor(CareTaskType type, ScheduleTarget target) => switch (target) {
      PlantTarget(:final plantId) => '${type.name}-plant-$plantId',
      ZoneTarget(:final zoneId) => '${type.name}-zone-$zoneId',
    };

/// Các việc đến hạn của những cây ở cùng một chỗ, để xác nhận một lần.
class DueGroup extends Equatable {
  const DueGroup({
    required this.key,
    required this.title,
    required this.tasks,
    this.zoneId,
  });

  /// `zone:ID`, `space:ID` (phần chưa vẽ vùng) hoặc `none` (chưa đặt chỗ).
  final String key;
  final String title;
  final String? zoneId;
  final List<DueTask> tasks;

  List<String> get plantIds => [for (final t in tasks) t.plantId];
  int get maxOverdue => tasks.fold(0, (m, t) => t.daysOverdue > m ? t.daysOverdue : m);

  @override
  List<Object?> get props => [key, title, zoneId, tasks];
}

/// Một chỗ có cây đang nuôi và điều kiện thời tiết của nó.
class CareArea extends Equatable {
  const CareArea({
    required this.key,
    required this.title,
    required this.condition,
    required this.plantIds,
  });

  final String key;
  final String title;
  final ZoneCondition condition;
  final List<String> plantIds;

  @override
  List<Object?> get props => [key, title, condition, plantIds];
}

/// Một việc theo thời tiết cho một chỗ (FR4.2), kèm lý do (FR4.7).
class WeatherTask extends Equatable {
  const WeatherTask({
    required this.advice,
    required this.area,
    required this.text,
    required this.done,
  });

  final ActiveAdvice advice;
  final CareArea area;
  final String text;

  /// Đã xác nhận hôm nay.
  final bool done;

  String get key => '${advice.ruleId}|${area.key}';

  @override
  List<Object?> get props => [advice, area, text, done];
}

/// Ảnh chụp toàn bộ dữ liệu chăm sóc tại một ngày, để mọi màn hình (Hôm nay,
/// Bộ sưu tập, Sơ đồ, Hồ sơ cây) cùng đọc một kết quả tính.
class CareOverview {
  CareOverview({
    required List<Plant> plants,
    required List<Space> spaces,
    required List<Shelf> shelves,
    required List<CareEvent> events,
    required List<CareSchedule> schedules,
    required List<FertilizerType> fertilizerTypes,
    required DateTime today,
    this.weather,
    DueCalculator calculator = const DueCalculator(),
  })  : _plants = {for (final p in plants) p.id: p},
        _events = events,
        _schedules = schedules,
        _fertilizerTypes = {for (final f in fertilizerTypes) f.id: f},
        today = dateOnly(today),
        defaultFertilizeDays = calculator.defaultFertilizeIntervalDays,
        _resolver = LocationResolver(spaces: spaces, shelves: shelves) {
    fertilize = calculator.statuses(
      taskType: CareTaskType.fertilize,
      plants: plants,
      events: events,
      schedules: schedules,
      zoneIdOf: (p) => _resolver.resolve(p)?.zone?.id,
      today: today,
    );
  }

  final Map<String, Plant> _plants;
  final List<CareEvent> _events;
  final List<CareSchedule> _schedules;
  final Map<String, FertilizerType> _fertilizerTypes;
  final LocationResolver _resolver;
  final DateTime today;

  /// Thời tiết của thành phố người dùng; null khi chưa có dữ liệu.
  final WeatherSnapshot? weather;

  /// Chu kỳ bón mặc định của người dùng (Cài đặt).
  final int defaultFertilizeDays;

  /// Trạng thái bón phân của mọi cây đang nuôi.
  late final Map<String, PlantCareStatus> fertilize;

  Plant? plant(String id) => _plants[id];

  /// Việc bón phân đến hạn, quá hạn lâu nhất trước.
  late final List<DueTask> dueFertilize = [
    for (final s in fertilize.values)
      if (s.isDue) s.toDueTask(),
  ]..sort((a, b) {
      final byDays = b.daysOverdue.compareTo(a.daysOverdue);
      return byDays != 0 ? byDays : _plantOrder(a.plantId, b.plantId);
    });

  /// Cây đã quá hạn bón (không tính đến hạn hôm nay), để đánh dấu trên thẻ và sơ đồ.
  late final Set<String> overduePlantIds = {
    for (final s in fertilize.values)
      if (s.isOverdue) s.plantId,
  };

  /// Số cây quá hạn bón đang nằm trên một kệ.
  int overdueOnShelf(String shelfId) => overduePlantIds.where((id) {
        final placement = _plants[id]?.placement;
        return placement is OnShelf && placement.shelfId == shelfId;
      }).length;

  int _plantOrder(String a, String b) {
    final pa = _plants[a], pb = _plants[b];
    return (pa?.code ?? a).compareTo(pb?.code ?? b);
  }

  /// Việc đến hạn gom theo chỗ đặt: vùng, phần chưa vẽ vùng của không gian,
  /// hoặc "Chưa đặt chỗ". Nhóm quá hạn lâu nhất lên trước.
  late final List<DueGroup> dueGroups = () {
    final tasks = <String, List<DueTask>>{};
    final titles = <String, String>{};
    final zoneIds = <String, String?>{};
    for (final t in dueFertilize) {
      final plant = _plants[t.plantId]!;
      final loc = _resolver.resolve(plant);
      final String key;
      if (loc == null) {
        key = 'none';
        titles[key] = 'Chưa đặt chỗ';
      } else if (loc.zone case final zone?) {
        key = 'zone:${zone.id}';
        titles[key] = '${loc.space.name} · ${zone.name}';
        zoneIds[key] = zone.id;
      } else {
        key = 'space:${loc.space.id}';
        titles[key] = '${loc.space.name} · ${conditionLabel(loc.condition)}';
      }
      (tasks[key] ??= []).add(t);
    }
    final groups = [
      for (final e in tasks.entries)
        DueGroup(key: e.key, title: titles[e.key]!, tasks: e.value, zoneId: zoneIds[e.key]),
    ];
    groups.sort((a, b) {
      if (a.key == 'none' || b.key == 'none') return a.key == 'none' ? 1 : -1;
      final byDays = b.maxOverdue.compareTo(a.maxOverdue);
      return byDays != 0 ? byDays : a.title.compareTo(b.title);
    });
    return groups;
  }();

  /// Lần bón tới gần nhất khi hôm nay không có việc: ngày và số cây.
  ({DateTime date, int count})? get nextFertilize {
    DateTime? next;
    var count = 0;
    for (final s in fertilize.values) {
      if (s.isDue) continue;
      if (next == null || s.nextDue.isBefore(next)) {
        next = s.nextDue;
        count = 1;
      } else if (s.nextDue == next) {
        count++;
      }
    }
    return next == null ? null : (date: next, count: count);
  }

  /// Nhật ký của một cây, mới nhất trước (S3).
  List<CareEvent> journalFor(String plantId) =>
      [for (final e in _events) if (e.involves(plantId)) e]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  /// Những việc đã ghi cho ngày hôm nay, mới nhất trước (bỏ bản ghi không gắn cây).
  late final List<CareEvent> doneToday = [
    for (final e in _events)
      if (e.plantIds.isNotEmpty && dateOnly(e.occurredAt) == today) e,
  ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  /// Loại phân dùng ở lần bón gần nhất còn tồn tại; mặc định cho lần sau (FR3.4).
  late final FertilizerType? lastFertilizer = () {
    CareEvent? latest;
    for (final e in _events) {
      if (e.type != CareTaskType.fertilize || e.fertilizerTypeId == null) continue;
      if (!_fertilizerTypes.containsKey(e.fertilizerTypeId)) continue;
      if (latest == null || e.occurredAt.isAfter(latest.occurredAt)) latest = e;
    }
    return latest == null ? null : _fertilizerTypes[latest.fertilizerTypeId];
  }();

  String? fertilizerName(String? id) => id == null ? null : _fertilizerTypes[id]?.name;

  /// Chu kỳ bón phân riêng của một vùng, nếu có.
  int? zoneInterval(String zoneId) {
    for (final s in _schedules) {
      if (s.taskType == CareTaskType.fertilize && s.target == ZoneTarget(zoneId)) {
        return s.intervalDays;
      }
    }
    return null;
  }

  /// Vùng chứa một cây (qua vị trí trên sơ đồ hoặc vị trí của kệ).
  String? zoneIdOf(String plantId) {
    final p = _plants[plantId];
    return p == null ? null : _resolver.resolve(p)?.zone?.id;
  }

  /// Các chỗ có cây đang nuôi đã đặt (cây chưa đặt không có điều kiện thời tiết),
  /// theo tên. Cùng cách gom với Cloud Functions (digest/build.ts).
  late final List<CareArea> areas = () {
    final keys = <String, ({String title, ZoneCondition condition, List<String> ids})>{};
    for (final p in _plants.values) {
      if (!p.isAlive) continue;
      final loc = _resolver.resolve(p);
      if (loc == null) continue;
      final zone = loc.zone;
      final key = zone != null ? 'zone:${zone.id}' : 'space:${loc.space.id}';
      final title = '${loc.space.name} · ${zone?.name ?? conditionLabel(loc.condition)}';
      (keys[key] ??= (title: title, condition: loc.condition, ids: [])).ids.add(p.id);
    }
    final list = [
      for (final e in keys.entries)
        CareArea(key: e.key, title: e.value.title, condition: e.value.condition, plantIds: e.value.ids),
    ]..sort((a, b) => a.title.compareTo(b.title));
    return list;
  }();

  /// Việc theo thời tiết hôm nay, theo thứ tự quy tắc rồi theo chỗ. Quy tắc hôm nay
  /// không nhắc (giữa đợt mưa, nắng nóng) không tạo việc.
  List<WeatherTask> weatherTasks(DateTime now) {
    final w = weather;
    if (w == null || !w.isUsableAt(now)) return const [];
    return [
      for (final a in w.active.where((a) => a.remind))
        for (final area in areas)
          if (a.advice[area.condition] case final text?)
            WeatherTask(
              advice: a,
              area: area,
              text: text,
              done: doneToday.any((e) =>
                  e.ruleId == a.ruleId && area.plantIds.every(e.plantIds.contains)),
            ),
    ];
  }

  /// Ghi chú cho phần bón phân khi thời tiết khuyên hoãn/bón bù/tránh nắng gắt.
  String? fertilizeNote(DateTime now) {
    final w = weather;
    if (w == null || !w.isUsableAt(now)) return null;
    for (final a in w.active) {
      if (a.fertilizeText case final text?) return '$text: ${a.reason[0].toLowerCase()}${a.reason.substring(1)}';
    }
    return null;
  }

  /// ID cây đang nuôi trong một vùng, để ghi việc cho cả vùng.
  List<String> alivePlantIdsInZone(String zoneId) =>
      _resolver.alivePlantIdsInZone(_plants.values, zoneId);
}
