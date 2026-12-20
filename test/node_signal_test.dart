import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/app_constants.dart';
import 'package:water_level_monitor/models/device_status_model.dart';

void main() {
  const good = AppConstants.signalGood, ok = AppConstants.signalOk,
        weak = AppConstants.signalWeak, none = AppConstants.signalNone;

  test('RSSI only (hub < 2.6.1)', () {
    expect(DeviceStatusModel.signalQuality(-70, null), good);
    expect(DeviceStatusModel.signalQuality(-90, null), good);
    expect(DeviceStatusModel.signalQuality(-92, null), ok);
    expect(DeviceStatusModel.signalQuality(-105, null), ok);
    expect(DeviceStatusModel.signalQuality(-110, null), weak);
  });

  test('worse of RSSI and SNR wins', () {
    expect(DeviceStatusModel.signalQuality(-80, 9.5), good);
    expect(DeviceStatusModel.signalQuality(-80, 2.0), ok);
    expect(DeviceStatusModel.signalQuality(-80, -3.0), weak);
    expect(DeviceStatusModel.signalQuality(-110, 9.0), weak);
  });

  DeviceStatusModel s({bool? paired = true, int? rssi = -80, String v = 'valid'}) =>
      DeviceStatusModel(waterLevelPercent: 50, levelValidity: v, motorState: 'idle',
          motorMode: 'auto', hubStatus: 'online', activeAlertCount: 0,
          inletFlowDetected: false, rssi: rssi, nodeSnr: 8, nodePaired: paired);

  test('none when unpaired, never heard or stale', () {
    expect(s().nodeSignal, good);
    expect(s(paired: false).nodeSignal, none);
    expect(s(rssi: null).nodeSignal, none);
    expect(s(v: 'stale').nodeSignal, none);
  });
}
