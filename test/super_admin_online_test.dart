import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/features/super_admin/providers/super_admin_providers.dart';
import 'package:water_level_monitor/features/user/providers/user_device_provider.dart';
import 'package:water_level_monitor/models/device_status_model.dart';

DeviceStatusModel _status(String hub, Duration ago) => DeviceStatusModel(
      waterLevelPercent: 50,
      levelValidity: 'valid',
      motorState: 'idle',
      motorMode: 'auto',
      hubStatus: hub,
      activeAlertCount: 0,
      inletFlowDetected: false,
      lastSeenAt: DateTime.now().subtract(ago),
    );

void main() {
  test('super admin online = heartbeat in the last 45 s, not the hubOnline flag', () async {
    final statuses = <String, DeviceStatusModel?>{
      'fresh':   _status('online', const Duration(seconds: 10)),
      'silent':  _status('online', const Duration(hours: 12)),   // lost power: flag still true
      'offline': _status('offline', const Duration(seconds: 5)), // clean offline
      'none':    null,                                           // never reported
    };
    final c = ProviderContainer(overrides: [
      onlineClockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      allDeviceIdsProvider.overrideWith((ref) => Stream.value(statuses.keys.toList())),
      deviceStatusProvider.overrideWith((ref, id) => Stream.value(statuses[id])),
    ]);
    addTearDown(c.dispose);

    c.listen(onlineDevicesProvider, (_, _) {});
    for (final id in statuses.keys) {
      c.listen(hubOnlineProvider(id), (_, _) {});
    }
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(c.read(hubOnlineProvider('fresh')), isTrue);
    expect(c.read(hubOnlineProvider('silent')), isFalse);
    expect(c.read(hubOnlineProvider('offline')), isFalse);
    expect(c.read(hubOnlineProvider('none')), isFalse);
    expect(c.read(onlineDevicesProvider).valueOrNull, 1);
  });
}
