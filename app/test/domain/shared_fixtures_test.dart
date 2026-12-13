import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/data/mappers/mappers.dart';
import 'package:kieng_la/domain/logic/care_overview.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/plant.dart';

/// Cùng bộ dữ liệu mẫu với firebase/functions/src/care/due.test.ts, để bản Dart
/// (màn Hôm nay) và bản TypeScript (bản tin 17:00) tính hạn bón giống nhau.
void main() {
  final fixtures = jsonDecode(File('../shared/fixtures/care_cases.json').readAsStringSync()) as Map<String, dynamic>;
  final base = fixtures['base'] as Map<String, dynamic>;
  Json json(Object? o) => (o as Map).cast<String, Object?>();

  final spaces = [for (final s in base['spaces'] as List) spaceFromJson(json(s)['id'] as String, json(s))];
  final shelves = [for (final s in base['shelves'] as List) shelfFromJson(json(s)['id'] as String, json(s))];
  final plants = [
    for (final p in base['plants'] as List)
      Plant(
        id: json(p)['id'] as String,
        code: json(p)['code'] as String,
        cultivarName: json(p)['cultivarName'] as String,
        purchaseDate: DateTime(2026, 1, 1),
        status: PlantStatus.values.byName(json(p)['status'] as String),
        placement: placementFromJson(json(json(p)['placement'])),
      ),
  ];

  for (final c in (fixtures['cases'] as List).cast<Map<String, dynamic>>()) {
    test('dữ liệu mẫu dùng chung: ${c['name']}', () {
      final events = [
        for (final e in c['events'] as List)
          CareEvent(
            id: json(e)['id'] as String,
            type: CareTaskType.values.byName(json(e)['type'] as String),
            occurredAt: DateTime.parse(json(e)['occurredAt'] as String),
            plantIds: (json(e)['plantIds'] as List).cast<String>(),
          ),
      ];
      final schedules = [for (final s in c['schedules'] as List) scheduleFromJson(json(s)['id'] as String, json(s))];
      final o = CareOverview(
        plants: plants,
        spaces: spaces,
        shelves: shelves,
        events: events,
        schedules: schedules,
        fertilizerTypes: const [],
        today: DateTime.parse(c['today'] as String),
      );
      final expected = c['expected'] as Map<String, dynamic>;
      expect([for (final t in o.dueFertilize) [t.plantId, t.daysOverdue]], expected['due']);
      expect([for (final g in o.dueGroups) [g.key, g.title, g.plantIds]], expected['groups']);
    });
  }
}
