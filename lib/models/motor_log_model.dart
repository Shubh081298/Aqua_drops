import 'package:cloud_firestore/cloud_firestore.dart';

/// One motor-run record from the motorLogs sub-collection.
class MotorLogModel {
  const MotorLogModel({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.startedBy,
    this.endedBy = '',
    this.startLevel = 0,
    this.endLevel = 0,
    this.peakCurrentAmps = 0.0,
    this.timeApprox = false,
    this.runAvgAmps,
    this.runPeakAmps,
    this.waterArrivalSeconds,
    this.fillSeconds,
  });

  final String   id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int      durationSeconds;  // seconds motor ran
  final String   startedBy;        // 'auto' | 'manual' | uid
  final String   endedBy;          // 'auto' | 'manual' | uid
  final int      startLevel;       // tank level % when motor started
  final int      endLevel;         // tank level % when motor stopped
  final double   peakCurrentAmps;
  final bool     timeApprox;       // hub clock was a guess when recorded
  /// Hub fw 2.6.0+: average / peak current from 30 s after the start to the stop.
  /// null for runs too short to measure (< 35 s) and for older hubs.
  final double?  runAvgAmps;
  final double?  runPeakAmps;
  /// Hub fw 2.7.0+: seconds from the motor start until water reached the inlet,
  /// and from then until the run ended. Both null when the inlet never got wet
  /// in this run (and for older hubs).
  final int?     waterArrivalSeconds;
  final int?     fillSeconds;

  Duration get duration => Duration(seconds: durationSeconds);

  String get durationFormatted {
    if (durationSeconds < 60) return '${durationSeconds}s';
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    if (m < 60) return s == 0 ? '${m}m' : '${m}m ${s}s';
    final h = m ~/ 60;
    final rm = m % 60;
    return rm == 0 ? '${h}h' : '${h}h ${rm}m';
  }

  factory MotorLogModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    return MotorLogModel.fromMap(doc.id, doc.data() ?? {});
  }

  /// Parses one motorLogs map (fields missing on older hubs → defaults / null).
  factory MotorLogModel.fromMap(String id, Map<String, dynamic> d) {
    final ts = d['startedAt'];
    final te = d['endedAt'];
    return MotorLogModel(
      id:              id,
      startedAt:       ts is Timestamp ? ts.toDate() : DateTime.now(),
      endedAt:         te is Timestamp ? te.toDate() : DateTime.now(),
      durationSeconds: (d['durationSeconds'] as num?)?.toInt() ?? 0,
      startedBy:       d['startedBy'] as String? ?? 'auto',
      endedBy:         d['endedBy']   as String? ?? '',
      startLevel:      (d['startLevel']      as num?)?.toInt()    ?? 0,
      endLevel:        (d['endLevel']        as num?)?.toInt()    ?? 0,
      peakCurrentAmps: (d['peakCurrentAmps'] as num?)?.toDouble() ?? 0.0,
      timeApprox:      d['timeApprox'] as bool? ?? false,
      runAvgAmps:      (d['runAvgAmps']  as num?)?.toDouble(),
      runPeakAmps:     (d['runPeakAmps'] as num?)?.toDouble(),
      waterArrivalSeconds: (d['waterArrivalSeconds'] as num?)?.toInt(),
      fillSeconds:         (d['fillSeconds']         as num?)?.toInt(),
    );
  }
}
