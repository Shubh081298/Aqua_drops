import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';

/// devices/{id}/linkTest/current — result of the 60 s link check (hub fw 2.6.2).
class LinkTestModel {
  const LinkTestModel({
    this.state = AppConstants.linkIdle,
    this.startedAt,
    this.endedAt,
    this.reason = '',
    this.nodeId,
    this.windowSeconds = 60,
    this.reportIntervalSec,
    this.packetsHeard,
    this.packetsExpected,
    this.rssiAvg,
    this.rssiMin,
    this.rssiMax,
    this.snrAvg,
    this.snrMin,
    this.noiseFloorDbm,
    this.noiseSamples,
    this.badFrames,
    this.freqErrKhz,
  });

  final String    state;            // idle | running | done | refused
  final DateTime? startedAt, endedAt;
  final String    reason;           // only for refused
  final String?   nodeId;
  final int       windowSeconds;
  final int?      reportIntervalSec; // 10 (mains) or 20 (battery), used for packetsExpected
  final int?      packetsHeard, packetsExpected;
  final int?      rssiAvg, rssiMin, rssiMax;
  final double?   snrAvg, snrMin;
  final int?      noiseFloorDbm;    // median idle RSSI; null if < 5 samples
  final int?      noiseSamples;
  final int?      badFrames;
  final double?   freqErrKhz;       // average, null if none measured

  bool get isRunning => state == AppConstants.linkRunning;
  bool get isDone    => state == AppConstants.linkDone;

  /// 0..100. Capped: a mains node also sends at once on every change, so it
  /// can send more than expected.
  int? get reliabilityPct {
    final e = packetsExpected, h = packetsHeard;
    if (e == null || h == null || e <= 0) return null;
    return (h * 100 / e).round().clamp(0, 100);
  }

  /// Signal above the noise in dB (rssiAvg − noiseFloorDbm), null if unknown.
  int? get marginDb =>
      (rssiAvg != null && noiseFloorDbm != null) ? rssiAvg! - noiseFloorDbm! : null;

  /// Seconds left while running (from startedAt), else null.
  int? secondsLeft([DateTime? now]) {
    if (!isRunning || startedAt == null) return null;
    final left = windowSeconds - (now ?? DateTime.now()).difference(startedAt!).inSeconds;
    return left < 0 ? 0 : left;
  }

  factory LinkTestModel.fromMap(Map<String, dynamic>? d) {
    if (d == null) return const LinkTestModel();
    int? i(String k) => (d[k] as num?)?.toInt();
    double? f(String k) => (d[k] as num?)?.toDouble();
    return LinkTestModel(
      state:             d['state'] as String? ?? AppConstants.linkIdle,
      startedAt:         (d['startedAt'] as Timestamp?)?.toDate(),
      endedAt:           (d['endedAt'] as Timestamp?)?.toDate(),
      reason:            d['reason'] as String? ?? '',
      nodeId:            d['nodeId'] as String?,
      windowSeconds:     i('windowSeconds') ?? 60,
      reportIntervalSec: i('reportIntervalSec'),
      packetsHeard:      i('packetsHeard'),
      packetsExpected:   i('packetsExpected'),
      rssiAvg:           i('rssiAvg'),
      rssiMin:           i('rssiMin'),
      rssiMax:           i('rssiMax'),
      snrAvg:            f('snrAvg'),
      snrMin:            f('snrMin'),
      noiseFloorDbm:     i('noiseFloorDbm'),
      noiseSamples:      i('noiseSamples'),
      badFrames:         i('badFrames'),
      freqErrKhz:        f('freqErrKhz'),
    );
  }
}
