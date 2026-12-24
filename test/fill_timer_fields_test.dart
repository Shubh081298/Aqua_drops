import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/models/device_status_model.dart';
import 'package:water_level_monitor/models/motor_log_model.dart';

/// Hub fw 2.7.0 fill-timer fields: read when present, null on older hubs.
void main() {
  group('status/current', () {
    test('older hub (fields missing) → null', () {
      final s = DeviceStatusModel.fromMap({'waterLevelPercent': 40, 'hubOnline': true});
      expect(s.inletWetSince, isNull);
      expect(s.fillMinutesPerPercent, isNull);
      expect(s.waterLevelPercent, 40);
    });

    test('2.7.0 hub → values', () {
      final t = DateTime.utc(2026, 12, 24, 10, 30);
      final s = DeviceStatusModel.fromMap({
        'inletWetSince': Timestamp.fromDate(t),
        'fillMinutesPerPercent': 0.5,
      });
      expect(s.inletWetSince!.toUtc(), t);
      expect(s.fillMinutesPerPercent, 0.5);
    });

    test('explicit nulls (motor off / not learned) → null', () {
      final s = DeviceStatusModel.fromMap({'inletWetSince': null, 'fillMinutesPerPercent': null});
      expect(s.inletWetSince, isNull);
      expect(s.fillMinutesPerPercent, isNull);
    });

    test('integer fill speed is read as double', () {
      expect(DeviceStatusModel.fromMap({'fillMinutesPerPercent': 2}).fillMinutesPerPercent, 2.0);
    });
  });

  group('motorLogs', () {
    final start = Timestamp.fromDate(DateTime.utc(2026, 12, 24, 10));
    final end   = Timestamp.fromDate(DateTime.utc(2026, 12, 24, 10, 20));

    test('older hub → null', () {
      final m = MotorLogModel.fromMap('a', {'startedAt': start, 'endedAt': end, 'durationSeconds': 1200});
      expect(m.id, 'a');
      expect(m.waterArrivalSeconds, isNull);
      expect(m.fillSeconds, isNull);
      expect(m.durationSeconds, 1200);
    });

    test('2.7.0 hub → values', () {
      final m = MotorLogModel.fromMap('b', {
        'startedAt': start, 'endedAt': end, 'durationSeconds': 1200,
        'waterArrivalSeconds': 18, 'fillSeconds': 1182,
      });
      expect(m.waterArrivalSeconds, 18);
      expect(m.fillSeconds, 1182);
    });

    test('never wet → null', () {
      final m = MotorLogModel.fromMap('c', {'waterArrivalSeconds': null, 'fillSeconds': null});
      expect(m.waterArrivalSeconds, isNull);
      expect(m.fillSeconds, isNull);
    });
  });
}
