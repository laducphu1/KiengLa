import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/models/settings.dart';
import '../../domain/models/space.dart';
import '../../domain/repositories/repositories.dart';
import '../pages/collection_page.dart';
import '../spaces/space_dialogs.dart';
import '../spaces/space_map.dart';
import '../spaces/spaces_cubit.dart';

/// S6 Thiết lập lần đầu (H1). Chỉ thành phố là bắt buộc (đã chọn sẵn Huế);
/// mọi bước khác bỏ qua được. Quyền thông báo xin ở M4, khi đã có bản tin.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, required this.initial});

  final UserSettings initial;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => SpacesCubit(context.read<Repositories>()),
        child: _OnboardingFlow(initial: initial),
      );
}

class _OnboardingFlow extends StatefulWidget {
  const _OnboardingFlow({required this.initial});

  final UserSettings initial;

  @override
  State<_OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<_OnboardingFlow> {
  static const _steps = 5;
  int _step = 0;
  late City _city = widget.initial.city;
  late TimeOfDay _time =
      TimeOfDay(hour: widget.initial.digestHour, minute: widget.initial.digestMinute);
  final _spaceName = TextEditingController(text: 'Ban công');
  SpaceShape _shape = SpaceShape.wide;
  ZoneCondition _rest = ZoneCondition.rainExposed;
  String? _spaceId;

  @override
  void dispose() {
    _spaceName.dispose();
    super.dispose();
  }

  void _next() => setState(() => _step++);

  Future<void> _finish({bool addPlant = false}) async {
    final settings = context.read<Repositories>().settings;
    if (addPlant) await addPlantAndReport(context);
    await settings.save(widget.initial.copyWith(
      city: _city,
      digestHour: _time.hour,
      digestMinute: _time.minute,
      onboardingDone: true,
    ));
  }

  Future<void> _createSpace() async {
    _spaceId = await context.read<SpacesCubit>().createSpace(
          name: _spaceName.text,
          shape: _shape,
          defaultCondition: _rest,
        );
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final (title, body, primary, primaryLabel, canSkip) = switch (_step) {
      0 => ('Bạn trồng cây ở đâu?', _cityStep(), _next, 'Tiếp', false),
      1 => ('Giờ nhận bản tin', _timeStep(), _next, 'Tiếp', true),
      2 => (
          'Không gian đầu tiên',
          _spaceStep(),
          _spaceName.text.trim().isEmpty ? null : _createSpace,
          'Tạo',
          true,
        ),
      3 => ('Vẽ phần có mái che', _zoneStep(), _next, 'Tiếp', true),
      _ => ('Xong', _doneStep(), () => _finish(addPlant: true), 'Thêm cây đầu tiên', false),
    };
    // Bỏ qua bước tạo không gian thì bỏ luôn bước vẽ vùng.
    void skip() => setState(() => _step = _step == 2 ? 4 : _step + 1);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('Bước ${_step + 1}/$_steps')),
          ),
        ],
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            if (canSkip || _step == 4) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: canSkip ? skip : _finish,
                  child: Text(canSkip ? 'Bỏ qua' : 'Để sau'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(child: FilledButton(onPressed: primary, child: Text(primaryLabel))),
          ]),
        ),
      ),
    );
  }

  Widget _cityStep() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Thành phố dùng để lấy dự báo thời tiết cho bản tin hằng ngày.'),
          const SizedBox(height: 8),
          RadioGroup<City>(
            groupValue: _city,
            onChanged: (v) => setState(() => _city = v!),
            child: Column(children: [
              for (final c in City.values)
                RadioListTile<City>(
                  value: c,
                  title: Text(c.label),
                  subtitle: Text(c.hasWeatherRules
                      ? 'Có lời khuyên theo thời tiết'
                      : 'Chưa có quy tắc thời tiết; vẫn nhắc việc theo lịch'),
                ),
            ]),
          ),
        ],
      );

  Widget _timeStep() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Mỗi ngày tối đa một thông báo, gom mọi việc cần làm, vào giờ bạn rảnh tay.'),
          const SizedBox(height: 24),
          Center(
            child: OutlinedButton.icon(
              key: const Key('digest-time'),
              icon: const Icon(Icons.schedule),
              label: Text(_time.format(context), style: Theme.of(context).textTheme.headlineSmall),
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _time,
                  helpText: 'Giờ nhận bản tin',
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
                    child: child!,
                  ),
                );
                if (t != null) setState(() => _time = t);
              },
            ),
          ),
        ],
      );

  Widget _spaceStep() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Một không gian là một chỗ đặt cây có sơ đồ riêng, ví dụ ban công.'),
          const SizedBox(height: 16),
          TextField(
            key: const Key('onboarding-space-name'),
            controller: _spaceName,
            decoration: const InputDecoration(labelText: 'Tên', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Text('Hình dạng'),
          const SizedBox(height: 8),
          SegmentedButton<SpaceShape>(
            segments: [for (final s in SpaceShape.values) ButtonSegment(value: s, label: Text(s.label))],
            selected: {_shape},
            onSelectionChanged: (v) => setState(() => _shape = v.single),
          ),
          const SizedBox(height: 16),
          const Text('Phần chưa vẽ vùng là'),
          RadioGroup<ZoneCondition>(
            groupValue: _rest,
            onChanged: (v) => setState(() => _rest = v!),
            child: Column(children: [
              for (final c in ZoneCondition.values)
                RadioListTile<ZoneCondition>(value: c, title: Text(conditionLabel(c))),
            ]),
          ),
        ],
      );

  Widget _zoneStep() {
    final state = context.watch<SpacesCubit>().state;
    final space = state.spaces.where((s) => s.id == _spaceId).firstOrNull;
    final cubit = context.read<SpacesCubit>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Kéo trên sơ đồ để tô phần có mái che. '
            'Phần còn lại là vùng ${conditionLabel(_rest).toLowerCase()}. '
            'Chạm vào vùng đã vẽ để đổi loại hoặc xoá.'),
        const SizedBox(height: 16),
        if (space == null)
          const Center(child: CircularProgressIndicator())
        else
          SpaceMap(
            space: space,
            shelves: const [],
            plants: const [],
            mode: MapMode.zones,
            shelfPlantCount: (_) => 0,
            onDropPlant: (_, _) {},
            onDropOnShelf: (_, _) {},
            onMoveShelf: (_, _) {},
            onDrawZone: (rect) => cubit.addZone(rect, ZoneCondition.covered),
            onTapZone: (zone) async {
              final choice = await showZoneSheet(context,
                  title: zone.name, current: zone.condition, allowDelete: true);
              switch (choice) {
                case PickCondition(:final condition):
                  await cubit.changeZone(zone.id, condition);
                case DeleteZone():
                  await cubit.deleteZone(zone.id);
                // Màn thiết lập không hiện các mục chăm sóc.
                case FertilizeZone() || EditZoneInterval() || null:
              }
            },
            onTapShelf: (_) {},
            onTapPlant: (_) {},
          ),
      ],
    );
  }

  Widget _doneStep() => const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Mỗi cây chỉ cần ảnh, tên dòng và ngày mua. '
            'Sau đó kéo cây vào đúng chỗ trong tab Không gian.'),
      );
}
