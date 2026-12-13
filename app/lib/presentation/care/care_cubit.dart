import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/logic/care_overview.dart';
import '../../domain/logic/due_calculator.dart';
import '../../domain/logic/dates.dart';
import '../../domain/logic/ids.dart';
import '../../domain/models/care.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/models/weather.dart';
import '../../domain/repositories/repositories.dart';

class CareState extends Equatable {
  CareState({
    required this.today,
    this.loaded = false,
    this.plants = const [],
    this.spaces = const [],
    this.shelves = const [],
    this.events = const [],
    this.schedules = const [],
    this.fertilizerTypes = const [],
    this.weather,
    this.city = City.hue,
    this.defaultFertilizeDays = 14,
  });

  final DateTime today;
  final bool loaded;
  final List<Plant> plants;
  final List<Space> spaces;
  final List<Shelf> shelves;
  final List<CareEvent> events;
  final List<CareSchedule> schedules;
  final List<FertilizerType> fertilizerTypes;
  final WeatherSnapshot? weather;
  final City city;
  final int defaultFertilizeDays;

  /// Tính một lần cho mỗi trạng thái; mọi màn hình đọc chung.
  late final CareOverview overview = CareOverview(
    plants: plants,
    spaces: spaces,
    shelves: shelves,
    events: events,
    schedules: schedules,
    fertilizerTypes: fertilizerTypes,
    today: today,
    weather: weather,
    calculator: DueCalculator(defaultFertilizeIntervalDays: defaultFertilizeDays),
  );

  CareState copyWith({
    DateTime? today,
    bool? loaded,
    List<Plant>? plants,
    List<Space>? spaces,
    List<Shelf>? shelves,
    List<CareEvent>? events,
    List<CareSchedule>? schedules,
    List<FertilizerType>? fertilizerTypes,
    WeatherSnapshot? Function()? weather,
    City? city,
    int? defaultFertilizeDays,
  }) =>
      CareState(
        today: today ?? this.today,
        loaded: loaded ?? this.loaded,
        plants: plants ?? this.plants,
        spaces: spaces ?? this.spaces,
        shelves: shelves ?? this.shelves,
        events: events ?? this.events,
        schedules: schedules ?? this.schedules,
        fertilizerTypes: fertilizerTypes ?? this.fertilizerTypes,
        weather: weather == null ? this.weather : weather(),
        city: city ?? this.city,
        defaultFertilizeDays: defaultFertilizeDays ?? this.defaultFertilizeDays,
      );

  @override
  List<Object?> get props =>
      [today, loaded, plants, spaces, shelves, events, schedules, fertilizerTypes, weather, city, defaultFertilizeDays];
}

/// Ghi việc chăm sóc, lịch chu kỳ và loại phân; dùng chung cho cả ứng dụng.
///
/// Mọi lệnh ghi trả về ngay khi bản ghi vào bộ nhớ cục bộ (save không chờ
/// máy chủ), nên chạm "Xong" vẫn tức thì khi mất mạng.
class CareCubit extends Cubit<CareState> {
  CareCubit(this._repos, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(CareState(today: dateOnly((clock ?? DateTime.now)()))) {
    var plantsLoaded = false, eventsLoaded = false;
    void markLoaded() {
      if (plantsLoaded && eventsLoaded && !state.loaded) emit(state.copyWith(loaded: true));
    }

    _subs = [
      _repos.plants.watchAll().listen((v) {
        plantsLoaded = true;
        emit(state.copyWith(plants: v));
        markLoaded();
      }),
      _repos.careEvents.watchAll().listen((v) {
        eventsLoaded = true;
        emit(state.copyWith(events: v));
        markLoaded();
      }),
      _repos.spaces.watchAll().listen((v) => emit(state.copyWith(spaces: v))),
      _repos.shelves.watchAll().listen((v) => emit(state.copyWith(shelves: v))),
      _repos.schedules.watchAll().listen((v) => emit(state.copyWith(schedules: v))),
      _repos.fertilizerTypes.watchAll().listen((v) => emit(state.copyWith(fertilizerTypes: v))),
      _repos.settings
          .watch()
          .map((s) => s.defaultFertilizeDays)
          .distinct()
          .listen((d) => emit(state.copyWith(defaultFertilizeDays: d))),
      // Đổi thành phố thì theo dõi thời tiết của thành phố mới.
      _repos.settings.watch().map((s) => s.city).distinct().listen((city) {
        emit(state.copyWith(city: city, weather: () => null));
        _weatherSub?.cancel();
        _weatherSub = _repos.weather.watch(city).listen((w) => emit(state.copyWith(weather: () => w)));
      }),
    ];
  }

  StreamSubscription<WeatherSnapshot?>? _weatherSub;

  /// Giờ hiện tại theo đồng hồ của cubit (test truyền giờ cố định).
  DateTime now() => _clock();

  final Repositories _repos;
  final DateTime Function() _clock;
  late final List<StreamSubscription<Object?>> _subs;

  /// Gọi khi ứng dụng mở lại: qua ngày mới thì tính lại việc đến hạn.
  void refreshDay() {
    final today = dateOnly(_clock());
    if (today != state.today) emit(state.copyWith(today: today));
  }

  /// Ghi một việc cho [plantIds] trong MỘT bản ghi. [day] khác hôm nay là ghi bù.
  Future<CareEvent?> log({
    required CareTaskType type,
    required List<String> plantIds,
    String? fertilizerTypeId,
    String? note,
    DateTime? day,
    String? ruleId,
    CareEventSource source = CareEventSource.manual,
  }) async {
    if (plantIds.isEmpty) return null;
    final now = _clock();
    final event = CareEvent(
      id: newId(),
      type: type,
      occurredAt: occurredAtFor(day ?? now, now),
      plantIds: List.unmodifiable(plantIds.toSet()),
      fertilizerTypeId: type == CareTaskType.fertilize ? fertilizerTypeId : null,
      note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
      ruleId: ruleId,
      source: source,
    );
    await _repos.careEvents.save(event);
    return event;
  }

  /// Bón phân với loại phân lần trước (FR3.4).
  Future<CareEvent?> fertilize(List<String> plantIds, {String? fertilizerTypeId, DateTime? day}) =>
      log(
        type: CareTaskType.fertilize,
        plantIds: plantIds,
        fertilizerTypeId: fertilizerTypeId ?? state.overview.lastFertilizer?.id,
        day: day,
      );

  /// Hoàn tác hoặc xoá một bản ghi.
  Future<void> deleteEvent(String eventId) => _repos.careEvents.delete(eventId);

  /// Đặt chu kỳ bón phân cho một cây hoặc một vùng; null để quay về mặc định.
  Future<void> setFertilizeInterval(ScheduleTarget target, int? days) {
    final id = scheduleIdFor(CareTaskType.fertilize, target);
    if (days == null) return _repos.schedules.delete(id);
    return _repos.schedules.save(CareSchedule(
      id: id,
      taskType: CareTaskType.fertilize,
      intervalDays: days,
      target: target,
    ));
  }

  Future<FertilizerType> addFertilizerType(String name) async {
    final type = FertilizerType(id: newId(), name: name.trim());
    await _repos.fertilizerTypes.save(type);
    return type;
  }

  Future<void> renameFertilizerType(FertilizerType type, String name) =>
      _repos.fertilizerTypes.save(FertilizerType(id: type.id, name: name.trim()));

  /// Bản ghi cũ vẫn giữ ID loại phân; nhật ký sẽ hiện "loại phân đã xoá".
  Future<void> deleteFertilizerType(String id) => _repos.fertilizerTypes.delete(id);

  /// Xác nhận một việc theo thời tiết cho cả chỗ đó (một bản ghi).
  Future<CareEvent?> confirmWeatherTask(WeatherTask task) => log(
        type: CareTaskType.check,
        plantIds: task.area.plantIds,
        note: task.text,
        ruleId: task.advice.ruleId,
        source: CareEventSource.digest,
      );

  @override
  Future<void> close() async {
    await _weatherSub?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
