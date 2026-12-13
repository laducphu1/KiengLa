import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/models/weather.dart';
import 'package:kieng_la/data/mappers/mappers.dart';
import 'package:kieng_la/domain/models/care.dart';
import 'package:kieng_la/domain/models/geometry.dart';
import 'package:kieng_la/domain/models/plant.dart';
import 'package:kieng_la/domain/models/settings.dart';
import 'package:kieng_la/domain/models/space.dart';

void main() {
  group('khứ hồi: ghi rồi đọc lại ra đúng thực thể', () {
    test('cây với mọi kiểu vị trí', () {
      for (final placement in const <PlantPlacement>[
        Unplaced(),
        OnMap(spaceId: 's1', point: NormalizedPoint(0.25, 0.75)),
        OnShelf(shelfId: 'k1', tier: 2, order: 3),
      ]) {
        final p = Plant(
          id: 'p1',
          code: 'KL-0007',
          cultivarName: 'Anthurium clarinervium',
          purchaseDate: DateTime(2026, 3, 12),
          photoPath: 'users/u/plants/p1/main.jpg',
          status: PlantStatus.alive,
          placement: placement,
          seller: 'Vườn A',
          priceVnd: 450000,
        );
        expect(plantFromJson('p1', plantToJson(p)), p);
      }
    });

    test('không gian kèm vùng', () {
      const s = Space(
        id: 's1',
        name: 'Ban công',
        defaultCondition: ZoneCondition.rainExposed,
        zones: [
          Zone(
            id: 'z1',
            name: 'Mái che',
            condition: ZoneCondition.covered,
            rect: NormalizedRect(left: 0, top: 0, width: 0.6, height: 1),
          ),
        ],
      );
      expect(spaceFromJson('s1', spaceToJson(s)), s);
    });

    test('hình dạng không gian; bản ghi cũ chưa có hình dạng thì mặc định gần vuông', () {
      const s = Space(
          id: 's', name: 'Ban công', defaultCondition: ZoneCondition.covered, shape: SpaceShape.wide);
      expect(spaceFromJson('s', spaceToJson(s)), s);
      final old = spaceToJson(s)..remove('shape');
      expect(spaceFromJson('s', old).shape, SpaceShape.square);
    });

    test('cài đặt người dùng; chưa có tài liệu thì dùng mặc định', () {
      const s = UserSettings(
          city: City.daNang, digestHour: 18, digestMinute: 30, onboardingDone: true, defaultFertilizeDays: 10);
      expect(settingsFromJson(settingsToJson(s)), s);
      expect(settingsToJson(s)['defaultFertilizeDays'], 10, reason: 'Cloud Functions đọc trường này');
      // Tài liệu cũ chưa có trường, hoặc giá trị hỏng: về 14 ngày.
      expect(settingsFromJson({'city': 'hue'}).defaultFertilizeDays, 14);
      expect(settingsFromJson({'defaultFertilizeDays': 0}).defaultFertilizeDays, 14);
      expect(settingsFromJson(null), const UserSettings());
    });

    test('kệ', () {
      const k = Shelf(
        id: 'k1',
        spaceId: 's1',
        name: 'Kệ sắt',
        position: NormalizedPoint(0.3, 0.2),
        tierCount: 3,
      );
      expect(shelfFromJson('k1', shelfToJson(k)), k);
    });

    test('nhật ký chăm sóc theo vùng', () {
      final e = CareEvent(
        id: 'e1',
        type: CareTaskType.fertilize,
        occurredAt: DateTime(2026, 12, 11, 17, 5),
        plantIds: const ['a', 'b'],
        fertilizerTypeId: 'f1',
        source: CareEventSource.digest,
      );
      expect(careEventFromJson('e1', careEventToJson(e)), e);
    });

    test('lịch chu kỳ cho cây và cho vùng', () {
      for (final target in const <ScheduleTarget>[
        PlantTarget('p1'),
        ZoneTarget('z1'),
      ]) {
        final s = CareSchedule(
            id: 's',
            taskType: CareTaskType.fertilize,
            intervalDays: 14,
            target: target);
        expect(scheduleFromJson('s', scheduleToJson(s)), s);
      }
    });
  });

  test('ngày mua lưu dạng chuỗi, không phụ thuộc múi giờ', () {
    final json = plantToJson(Plant(
      id: 'p',
      code: 'KL-0001',
      cultivarName: 'X',
      purchaseDate: DateTime(2026, 1, 5),
    ));
    expect(json['purchaseDate'], '2026-01-05');
  });

  test('thời điểm chăm sóc lưu dạng Timestamp', () {
    final json = careEventToJson(CareEvent(
      id: 'e',
      type: CareTaskType.water,
      occurredAt: DateTime(2026, 12, 11, 17),
      plantIds: const [],
    ));
    expect(json['occurredAt'], isA<Timestamp>());
  });

  test('giá trị enum lạ từ bản mới hơn rơi về mặc định thay vì lỗi', () {
    final p = plantFromJson('p', {
      'code': 'KL-0001',
      'cultivarName': 'X',
      'purchaseDate': '2026-01-01',
      'status': 'sold_at_auction',
      'placement': {'kind': 'hanging_basket'},
    });
    expect(p.status, PlantStatus.alive);
    expect(p.placement, const Unplaced());
  });

  test('thời tiết do Cloud Functions ghi đọc được; quy tắc thiếu loại vùng thì bỏ qua', () {
    final w = weatherFromJson({
      'fetchedAt': Timestamp.fromDate(DateTime(2026, 12, 12, 15)),
      'advice': {
        'missing': false,
        'summary': {'next24hRainMm': 48, 'next24hTempMaxC': 24.5, 'next24hHumidityMinPct': 90, 'rainDaysAhead': 2},
        'active': [
          {
            'ruleId': 'heavy_rain',
            'ruleVersion': 1,
            'situation': 'heavy_rain',
            'title': 'Mưa lớn',
            'reason': 'Dự báo mưa 48 mm trong 24 giờ tới',
            'advice': {'rainExposed': 'Kiểm tra lỗ thoát', 'covered': 'Tưới ít hơn'},
            'fertilize': {'action': 'postpone', 'text': 'Hoãn bón phân'},
          },
        ],
      },
    })!;
    expect(w.summary!.next24hRainMm, 48);
    expect(w.active.single.advice.keys, [ZoneCondition.covered, ZoneCondition.rainExposed]);
    expect(w.active.single.fertilizeAction, FertilizeAction.postpone);
    expect(w.active.single.remind, isTrue, reason: 'bộ quy tắc v1 không có remind: nhắc mỗi ngày');
    expect(weatherFromJson(null), isNull);
    expect(weatherFromJson({'fetchedAt': Timestamp.now()})!.missing, isTrue);
  });

  test('quy tắc v2: lời khuyên giữa đợt có remind false', () {
    final w = weatherFromJson({
      'fetchedAt': Timestamp.fromDate(DateTime(2026, 12, 12, 15)),
      'advice': {
        'missing': false,
        'summary': {'next24hRainMm': 20, 'next24hTempMaxC': 24, 'next24hHumidityMinPct': 90, 'rainDaysAhead': 3},
        'active': [
          {
            'ruleId': 'long_rain',
            'ruleVersion': 2,
            'title': 'Mưa kéo dài',
            'reason': 'Mưa 6 ngày liên tiếp, 10/12 đến 15/12',
            'remind': false,
            'advice': {'rainExposed': 'Kiểm tra dấu hiệu úng, vàng lá'},
          },
        ],
      },
    })!;
    expect(w.active.single.remind, isFalse);
  });

  test('cài đặt ghi phút trong ngày để máy chủ tìm người đến giờ bản tin', () {
    final j = settingsToJson(const UserSettings(digestHour: 17, digestMinute: 30));
    expect(j['digestMinuteOfDay'], 17 * 60 + 30);
  });

  test('bản ghi chăm sóc giữ quy tắc nguồn', () {
    final e = CareEvent(
        id: 'x', type: CareTaskType.check, occurredAt: DateTime(2026, 12, 12), plantIds: const ['a'], ruleId: 'heavy_rain');
    expect(careEventFromJson('x', careEventToJson(e)), e);
  });
}
