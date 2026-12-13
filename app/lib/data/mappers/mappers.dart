import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import '../../domain/models/care.dart';
import '../../domain/models/geometry.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/models/weather.dart';

/// Chuyển thực thể miền sang bản ghi Firestore và ngược lại.
///
/// Quy ước:
/// - ID nằm ở đường dẫn tài liệu, không lặp lại trong bản ghi.
/// - Ngày lịch (ngày mua) lưu dạng chuỗi "YYYY-MM-DD" để không lệch múi giờ.
/// - Thời điểm (lúc chăm sóc) lưu dạng Timestamp.
/// - Enum lưu theo tên; tên lạ (từ bản ứng dụng mới hơn) rơi về giá trị mặc định.
typedef Json = Map<String, Object?>;

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

String writeDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime readDate(Object? v) {
  final parts = (v as String).split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

Timestamp writeInstant(DateTime t) => Timestamp.fromDate(t);

DateTime readInstant(Object? v) => switch (v) {
      Timestamp t => t.toDate(),
      DateTime t => t,
      _ => throw FormatException('Không đọc được thời điểm: $v'),
    };

double _d(Object? v) => (v as num).toDouble();

// ---- Hình học -------------------------------------------------------------

Json pointToJson(NormalizedPoint p) => {'x': p.x, 'y': p.y};
NormalizedPoint pointFromJson(Json j) => NormalizedPoint(_d(j['x']), _d(j['y']));

Json rectToJson(NormalizedRect r) =>
    {'left': r.left, 'top': r.top, 'width': r.width, 'height': r.height};
NormalizedRect rectFromJson(Json j) => NormalizedRect(
      left: _d(j['left']),
      top: _d(j['top']),
      width: _d(j['width']),
      height: _d(j['height']),
    );

// ---- Cây ------------------------------------------------------------------

Json placementToJson(PlantPlacement p) => switch (p) {
      Unplaced() => {'kind': 'unplaced'},
      OnMap(:final spaceId, :final point) =>
        {'kind': 'map', 'spaceId': spaceId, ...pointToJson(point)},
      OnShelf(:final shelfId, :final tier, :final order) =>
        {'kind': 'shelf', 'shelfId': shelfId, 'tier': tier, 'order': order},
    };

PlantPlacement placementFromJson(Json? j) => switch (j?['kind']) {
      'map' => OnMap(spaceId: j!['spaceId'] as String, point: pointFromJson(j)),
      'shelf' => OnShelf(
          shelfId: j!['shelfId'] as String,
          tier: j['tier'] as int,
          order: j['order'] as int,
        ),
      _ => const Unplaced(),
    };

Json plantToJson(Plant p) => {
      'code': p.code,
      'cultivarName': p.cultivarName,
      'purchaseDate': writeDate(p.purchaseDate),
      'photoPath': p.photoPath,
      'status': p.status.name,
      'placement': placementToJson(p.placement),
      'seller': p.seller,
      'priceVnd': p.priceVnd,
      'scientificName': p.scientificName,
      'notes': p.notes,
    };

Plant plantFromJson(String id, Json j) => Plant(
      id: id,
      code: j['code'] as String,
      cultivarName: j['cultivarName'] as String,
      purchaseDate: readDate(j['purchaseDate']),
      photoPath: j['photoPath'] as String?,
      status: _enumByName(PlantStatus.values, j['status'], PlantStatus.alive),
      placement: placementFromJson((j['placement'] as Map?)?.cast<String, Object?>()),
      seller: j['seller'] as String?,
      priceVnd: j['priceVnd'] as int?,
      scientificName: j['scientificName'] as String?,
      notes: j['notes'] as String?,
    );

// ---- Không gian, vùng, kệ -------------------------------------------------
// Vùng nằm trong bản ghi của không gian: mỗi không gian chỉ có vài vùng và
// luôn được đọc cùng nhau, nên gộp lại để giảm số lượt đọc (K2: chi phí thấp).

Json zoneToJson(Zone z) => {
      'id': z.id,
      'name': z.name,
      'condition': z.condition.name,
      'rect': rectToJson(z.rect),
    };

Zone zoneFromJson(Json j) => Zone(
      id: j['id'] as String,
      name: j['name'] as String,
      condition: _enumByName(
          ZoneCondition.values, j['condition'], ZoneCondition.rainExposed),
      rect: rectFromJson((j['rect'] as Map).cast<String, Object?>()),
    );

Json spaceToJson(Space s) => {
      'name': s.name,
      'shape': s.shape.name,
      'defaultCondition': s.defaultCondition.name,
      'zones': [for (final z in s.zones) zoneToJson(z)],
    };

Space spaceFromJson(String id, Json j) => Space(
      id: id,
      name: j['name'] as String,
      defaultCondition: _enumByName(ZoneCondition.values,
          j['defaultCondition'], ZoneCondition.rainExposed),
      shape: _enumByName(SpaceShape.values, j['shape'], SpaceShape.square),
      zones: [
        for (final z in (j['zones'] as List? ?? const []))
          zoneFromJson((z as Map).cast<String, Object?>()),
      ],
    );

Json shelfToJson(Shelf s) => {
      'spaceId': s.spaceId,
      'name': s.name,
      'position': pointToJson(s.position),
      'tierCount': s.tierCount,
    };

Shelf shelfFromJson(String id, Json j) => Shelf(
      id: id,
      spaceId: j['spaceId'] as String,
      name: j['name'] as String,
      position: pointFromJson((j['position'] as Map).cast<String, Object?>()),
      tierCount: j['tierCount'] as int,
    );

// ---- Chăm sóc -------------------------------------------------------------

Json careEventToJson(CareEvent e) => {
      'type': e.type.name,
      'occurredAt': writeInstant(e.occurredAt),
      'plantIds': e.plantIds,
      'fertilizerTypeId': e.fertilizerTypeId,
      'note': e.note,
      'source': e.source.name,
      'ruleId': e.ruleId,
    };

CareEvent careEventFromJson(String id, Json j) => CareEvent(
      id: id,
      type: _enumByName(CareTaskType.values, j['type'], CareTaskType.note),
      occurredAt: readInstant(j['occurredAt']),
      plantIds: [for (final p in (j['plantIds'] as List? ?? const [])) p as String],
      fertilizerTypeId: j['fertilizerTypeId'] as String?,
      note: j['note'] as String?,
      source: _enumByName(
          CareEventSource.values, j['source'], CareEventSource.manual),
      ruleId: j['ruleId'] as String?,
    );

Json scheduleToJson(CareSchedule s) => {
      'taskType': s.taskType.name,
      'intervalDays': s.intervalDays,
      'target': switch (s.target) {
        PlantTarget(:final plantId) => {'kind': 'plant', 'id': plantId},
        ZoneTarget(:final zoneId) => {'kind': 'zone', 'id': zoneId},
      },
    };

CareSchedule scheduleFromJson(String id, Json j) {
  final target = (j['target'] as Map).cast<String, Object?>();
  return CareSchedule(
    id: id,
    taskType:
        _enumByName(CareTaskType.values, j['taskType'], CareTaskType.fertilize),
    intervalDays: j['intervalDays'] as int,
    target: target['kind'] == 'zone'
        ? ZoneTarget(target['id'] as String)
        : PlantTarget(target['id'] as String),
  );
}

Json fertilizerTypeToJson(FertilizerType f) => {'name': f.name};

// ---- Cài đặt người dùng (tài liệu users/{uid}) --------------------------------

Json settingsToJson(UserSettings s) => {
      'city': s.city.name,
      'digestHour': s.digestHour,
      'digestMinute': s.digestMinute,
      'onboardingDone': s.onboardingDone,
      // Cloud Functions cũng đọc trường này khi dựng bản tin.
      'defaultFertilizeDays': s.defaultFertilizeDays,
      // Cloud Functions tìm người dùng đến giờ bản tin theo trường này.
      'digestMinuteOfDay': s.digestHour * 60 + s.digestMinute,
    };

UserSettings settingsFromJson(Json? j) => j == null
    ? const UserSettings()
    : UserSettings(
        city: _enumByName(City.values, j['city'], City.hue),
        digestHour: (j['digestHour'] as int?) ?? 17,
        digestMinute: (j['digestMinute'] as int?) ?? 0,
        onboardingDone: (j['onboardingDone'] as bool?) ?? false,
        defaultFertilizeDays: _days(j['defaultFertilizeDays']),
      );

/// Chu kỳ đọc từ máy chủ; thiếu hoặc ngoài 1–365 thì về 14.
int _days(Object? v) => v is int && v >= 1 && v <= 365 ? v : 14;

FertilizerType fertilizerTypeFromJson(String id, Json j) =>
    FertilizerType(id: id, name: j['name'] as String);

// ---- Thời tiết (weather/{thành phố}, do Cloud Functions ghi) ------------------

const _actions = {
  'postpone': FertilizeAction.postpone,
  'catch_up': FertilizeAction.catchUp,
  'avoid_midday': FertilizeAction.avoidMidday,
};

/// Null khi tài liệu chưa có (chưa từng lấy được dự báo).
WeatherSnapshot? weatherFromJson(Json? j) {
  if (j == null || j['fetchedAt'] == null) return null;
  final advice = (j['advice'] as Map?)?.cast<String, Object?>();
  final summary = (advice?['summary'] as Map?)?.cast<String, Object?>();
  return WeatherSnapshot(
    fetchedAt: readInstant(j['fetchedAt']),
    missing: advice == null || advice['missing'] == true,
    summary: summary == null
        ? null
        : WeatherSummary(
            next24hRainMm: _d(summary['next24hRainMm']),
            next24hTempMaxC: _d(summary['next24hTempMaxC']),
            next24hHumidityMinPct: (summary['next24hHumidityMinPct'] as num).round(),
            rainDaysAhead: (summary['rainDaysAhead'] as num?)?.round() ?? 0,
          ),
    active: [
      for (final a in (advice?['active'] as List? ?? const []))
        _activeFromJson((a as Map).cast<String, Object?>()),
    ],
  );
}

ActiveAdvice _activeFromJson(Json j) {
  final fert = (j['fertilize'] as Map?)?.cast<String, Object?>();
  final advice = (j['advice'] as Map?)?.cast<String, Object?>() ?? const {};
  return ActiveAdvice(
    ruleId: j['ruleId'] as String,
    ruleVersion: (j['ruleVersion'] as num).toInt(),
    title: j['title'] as String,
    reason: j['reason'] as String,
    advice: {
      for (final c in ZoneCondition.values)
        if (advice[c.name] is String) c: advice[c.name] as String,
    },
    remind: j['remind'] as bool? ?? true, // bộ quy tắc v1 không có trường này
    fertilizeAction: _actions[fert?['action']],
    fertilizeText: fert?['text'] as String?,
  );
}
