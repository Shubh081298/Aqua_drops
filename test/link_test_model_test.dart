import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/models/link_test_model.dart';

void main() {
  test('empty doc = idle', () {
    final m = LinkTestModel.fromMap(null);
    expect(m.state, 'idle');
    expect(m.reliabilityPct, isNull);
  });

  test('done result: reliability capped, margin', () {
    final m = LinkTestModel.fromMap({
      'state': 'done', 'packetsHeard': 7, 'packetsExpected': 6,
      'rssiAvg': -92, 'noiseFloorDbm': -115, 'snrAvg': 6.5, 'freqErrKhz': null,
    });
    expect(m.isDone, isTrue);
    expect(m.reliabilityPct, 100);
    expect(m.marginDb, 23);
    expect(m.freqErrKhz, isNull);
    expect(LinkTestModel.fromMap({'packetsHeard': 4, 'packetsExpected': 6}).reliabilityPct, 67);
  });
}
