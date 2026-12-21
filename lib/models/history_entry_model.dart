import 'package:cloud_firestore/cloud_firestore.dart';

class HistoryEntryModel {
  const HistoryEntryModel({
    required this.id,
    required this.timestamp,
    required this.waterLevelPercent,
    required this.levelValidity,
    required this.motorState,
    this.motorCurrentAmps,
    this.inletFlowDetected = false,
    this.nodeRssi,
    this.nodeSnr,
  });

  final String   id;
  final DateTime timestamp;
  final int      waterLevelPercent;
  final String   levelValidity;
  final String   motorState;
  final double?  motorCurrentAmps;
  final bool     inletFlowDetected;
  final int?     nodeRssi;   // dBm, null = node not heard (hub fw 2.6.2+)
  final double?  nodeSnr;    // dB,  null = node not heard (hub fw 2.6.2+)

  bool get isValid => levelValidity == 'valid';

  factory HistoryEntryModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    final ts = d['timestamp'] as Timestamp? ?? d['lastSeenAt'] as Timestamp?;
    return HistoryEntryModel(
      id:                   doc.id,
      timestamp:            ts?.toDate() ?? DateTime.now(),
      waterLevelPercent:    (d['waterLevelPercent'] as num?)?.toInt() ?? 0,
      levelValidity:        d['levelValidity']       as String? ?? 'unknown',
      motorState:           d['motorState']          as String? ?? 'unknown',
      motorCurrentAmps:     (d['motorCurrentAmps']   as num?)?.toDouble(),
      inletFlowDetected:    d['inletFlowDetected']   as bool?   ?? false,
      nodeRssi:             (d['nodeRssi']           as num?)?.toInt(),
      nodeSnr:              (d['nodeSnr']            as num?)?.toDouble(),
    );
  }
}
