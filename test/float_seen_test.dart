import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/models/device_status_model.dart';

DeviceStatusModel _s(int? seen) => DeviceStatusModel(
      waterLevelPercent: 0, levelValidity: 'valid', motorState: 'idle',
      motorMode: 'auto', hubStatus: 'online', activeAlertCount: 0, inletFlowDetected: false,
      highestFloatSeen: seen);

void main() {
  test('older hub (field missing) → no hint', () => expect(_s(null).floatNotSeen(4), isNull));
  test('nothing seen yet → float 1', () => expect(_s(0).floatNotSeen(4), 1));
  test('top float never wet → float 4', () => expect(_s(3).floatNotSeen(4), 4));
  test('all 4 seen → no hint', () => expect(_s(4).floatNotSeen(4), isNull));
  test('3 levels set, 3 seen → no hint', () => expect(_s(3).floatNotSeen(3), isNull));
  test('levelCount 5 is capped at 4 floats', () => expect(_s(4).floatNotSeen(5), isNull));
}
