import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/env.dart';
import '../../domain/logic/ids.dart';
import '../../domain/logic/location_resolver.dart';
import '../../domain/logic/plant_code.dart';
import '../../domain/models/care.dart';
import '../../domain/models/geometry.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../../data/in_memory/in_memory_backend.dart';
import '../../domain/models/settings.dart';
import '../../domain/models/weather.dart';
import '../session/session_cubit.dart';

/// Ghi chú đánh dấu bản ghi do mục chẩn đoán tạo, để đếm và lọc riêng.
const diagnosticNote = 'Bản ghi thử M0';

/// Trang Chẩn đoán, chỉ có ở bản dev: kiểm tra tiêu chí "Xong khi" của M0 (ghi
/// khi mất mạng rồi thấy đồng bộ), thêm cây mẫu, đặt thời tiết mẫu.
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Chẩn đoán')),
        body: ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Chỉ có trong bản dev. Bản phát hành không có mục này.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          const _Diagnostics(),
        ]),
      );
}

class _Diagnostics extends StatelessWidget {
  const _Diagnostics();

  @override
  Widget build(BuildContext context) {
    final env = context.read<AppEnv>();
    final backend = context.read<Backend>();
    final session = context.watch<SessionCubit>().state;
    final repos = context.read<Repositories>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(title: const Text('Môi trường'), subtitle: Text(env.name)),
        ListTile(title: const Text('Nơi lưu dữ liệu'), subtitle: Text(backend.label)),
        if (session case SessionReady(:final userId, :final isAnonymous))
          ListTile(
            title: const Text('Người dùng'),
            subtitle: Text('$userId${isAnonymous ? ' (ẩn danh)' : ''}'),
          ),
        StreamBuilder<int>(
          stream: repos.photos.watchPendingUploads(),
          builder: (context, snap) => ListTile(
            title: const Text('Ảnh chờ tải lên'),
            subtitle: Text('${snap.data ?? 0} tệp'),
          ),
        ),
        ListTile(
          title: const Text('Cây mẫu để thử'),
          subtitle: const Text(
              '4 cây không ảnh: 2 ở vùng mái che đầu tiên, 1 ở phần còn lại, 1 chưa đặt; một cây đã bón 20 ngày trước.'),
          trailing: FilledButton.tonal(
            key: const Key('seed-demo'),
            onPressed: () => _seedDemo(context),
            child: const Text('Thêm'),
          ),
        ),
        if (backend is InMemoryBackend) _SampleWeather(backend: backend),
        StreamBuilder<List<CareEvent>>(
          stream: repos.careEvents.watchAll(),
          builder: (context, snap) {
            final count = (snap.data ?? const <CareEvent>[])
                .where((e) => e.note == diagnosticNote)
                .length;
            return ListTile(
              title: Text('Đã có $count bản ghi thử'),
              subtitle: const Text(
                  'Bật chế độ máy bay, ghi thử, rồi tắt chế độ máy bay để kiểm tra đồng bộ.'),
              trailing: FilledButton.tonal(
                onPressed: () => repos.careEvents.save(CareEvent(
                  id: newId(),
                  type: CareTaskType.note,
                  occurredAt: DateTime.now(),
                  plantIds: const [],
                  note: diagnosticNote,
                )),
                child: const Text('Ghi bản ghi thử'),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Tạo nhanh vài cây để thử nhắc bón phân (chỉ bản dev).
Future<void> _seedDemo(BuildContext context) async {
  final repos = context.read<Repositories>();
  final messenger = ScaffoldMessenger.of(context);
  final plants = await repos.plants.watchAll().first;
  final spaces = await repos.spaces.watchAll().first;
  final space = spaces.firstOrNull;
  final covered = space?.zones.where((z) => z.condition == ZoneCondition.covered).firstOrNull;

  NormalizedPoint? outside() {
    if (space == null) return null;
    for (final p in const [NormalizedPoint(0.85, 0.5), NormalizedPoint(0.5, 0.85), NormalizedPoint(0.15, 0.15)]) {
      if (LocationResolver.zoneAt(space, p) == null) return p;
    }
    return null;
  }

  final inZone = covered?.rect;
  final spots = <PlantPlacement>[
    if (space != null && inZone != null) ...[
      OnMap(spaceId: space.id, point: NormalizedPoint(inZone.left + inZone.width * 0.3, inZone.top + inZone.height * 0.4)),
      OnMap(spaceId: space.id, point: NormalizedPoint(inZone.left + inZone.width * 0.7, inZone.top + inZone.height * 0.6)),
    ] else ...[const Unplaced(), const Unplaced()],
    if (outside() case final p?) OnMap(spaceId: space!.id, point: p) else const Unplaced(),
    const Unplaced(),
  ];
  const names = ['Anthurium clarinervium', 'Philodendron gloriosum', 'Monstera adansonii', 'Alocasia zebrina'];
  final ids = <String>[];
  final codes = [for (final p in plants) p.code];
  for (var i = 0; i < names.length; i++) {
    final code = nextPlantCode(codes);
    codes.add(code);
    final id = newId();
    ids.add(id);
    await repos.plants.save(Plant(
      id: id,
      code: code,
      cultivarName: names[i],
      purchaseDate: DateTime(2026, 3 + i, 12),
      placement: spots[i],
    ));
  }
  await repos.careEvents.save(CareEvent(
    id: newId(),
    type: CareTaskType.fertilize,
    occurredAt: DateTime.now().subtract(const Duration(days: 20)),
    plantIds: [ids[2]],
  ));
  messenger.showSnackBar(const SnackBar(content: Text('Đã thêm 4 cây mẫu')));
}

/// Thời tiết mẫu để thử S1 khi chưa có Cloud Functions (chỉ bản dev chạy trong bộ nhớ).
class _SampleWeather extends StatelessWidget {
  const _SampleWeather({required this.backend});

  final InMemoryBackend backend;

  static const _rain = {
    ZoneCondition.rainExposed: 'Kiểm tra lỗ thoát, bỏ nước đĩa lót, che mặt đất nếu mưa dài; không tưới',
    ZoneCondition.covered: 'Vẫn tưới theo nhu cầu, lượng ít hơn ngày nắng',
  };
  static const _heat = {
    ZoneCondition.rainExposed: 'Tưới sáng sớm hoặc chiều mát, có thể 2 lần/ngày',
    ZoneCondition.covered: 'Tưới thường xuyên hơn, chậu nhỏ ưu tiên',
    ZoneCondition.indoor: 'Tăng độ ẩm cho kiểng lá',
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    void set(WeatherSnapshot? w) {
      backend.weather.set(City.hue, w);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đặt thời tiết mẫu cho Huế')));
    }

    return ListTile(
      title: const Text('Thời tiết mẫu (Huế)'),
      subtitle: Wrap(spacing: 8, children: [
        ActionChip(
          key: const Key('sample-rain'),
          label: const Text('Mưa lớn'),
          onPressed: () => set(WeatherSnapshot(
            fetchedAt: now,
            missing: false,
            summary: const WeatherSummary(
                next24hRainMm: 48, next24hTempMaxC: 24, next24hHumidityMinPct: 92, rainDaysAhead: 2),
            active: const [
              ActiveAdvice(
                ruleId: 'heavy_rain',
                ruleVersion: 1,
                title: 'Mưa lớn',
                reason: 'Dự báo mưa 48 mm trong 24 giờ tới',
                advice: _rain,
                fertilizeAction: FertilizeAction.postpone,
                fertilizeText: 'Hoãn bón phân',
              ),
            ],
          )),
        ),
        ActionChip(
          label: const Text('Giữa đợt mưa'),
          onPressed: () => set(WeatherSnapshot(
            fetchedAt: now,
            missing: false,
            summary: const WeatherSummary(
                next24hRainMm: 20, next24hTempMaxC: 25, next24hHumidityMinPct: 92, rainDaysAhead: 3),
            active: const [
              ActiveAdvice(
                ruleId: 'long_rain',
                ruleVersion: 2,
                title: 'Mưa kéo dài',
                reason: 'Mưa 6 ngày liên tiếp, 10/12 đến 15/12',
                remind: false,
                advice: {ZoneCondition.rainExposed: 'Kiểm tra dấu hiệu úng, vàng lá'},
                fertilizeAction: FertilizeAction.postpone,
                fertilizeText: 'Hoãn bón phân',
              ),
            ],
          )),
        ),
        ActionChip(
          label: const Text('Nắng nóng'),
          onPressed: () => set(WeatherSnapshot(
            fetchedAt: now,
            missing: false,
            summary: const WeatherSummary(
                next24hRainMm: 0, next24hTempMaxC: 37, next24hHumidityMinPct: 45, rainDaysAhead: 0),
            active: const [
              ActiveAdvice(
                ruleId: 'heat_dry',
                ruleVersion: 1,
                title: 'Nắng nóng, khô',
                reason: 'Dự báo 37°C, độ ẩm thấp nhất 45%',
                advice: _heat,
                fertilizeAction: FertilizeAction.avoidMidday,
                fertilizeText: 'Tránh bón lúc nắng gắt',
              ),
            ],
          )),
        ),
        ActionChip(
          label: const Text('Bình thường'),
          onPressed: () => set(WeatherSnapshot(
            fetchedAt: now,
            missing: false,
            summary: const WeatherSummary(
                next24hRainMm: 1.2, next24hTempMaxC: 27, next24hHumidityMinPct: 70, rainDaysAhead: 0),
          )),
        ),
        ActionChip(label: const Text('Không có dữ liệu'), onPressed: () => set(null)),
      ]),
    );
  }
}
