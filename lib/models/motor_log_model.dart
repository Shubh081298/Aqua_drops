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
    final d = doc.data() ?? {};
    final ts = d['startedAt'];
    final te = d['endedAt'];
    return MotorLogModel(
      id:              doc.id,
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
    );
  }
}
