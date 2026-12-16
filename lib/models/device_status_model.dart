import 'package:cloud_firestore/cloud_firestore.dart';

class DeviceStatusModel {
  const DeviceStatusModel({
    required this.waterLevelPercent,
    required this.levelValidity,
    required this.motorState,
    required this.motorMode,
    required this.hubStatus,
    required this.activeAlertCount,
    required this.inletFlowDetected,
    this.motorRunningSince,
    this.motorCurrentAmps,
    this.motorConfirmedRunning = false,
    this.rssi,
    this.lastSeenAt,
    this.ugTankLevelPercent    = 0,
    this.ugTankLevelValidity   = 'unknown',
    this.motorStateSince,
    this.cooldownSeconds,
    this.faultReason,
  });

  final int     waterLevelPercent;
  final String  levelValidity;
  final String  motorState;
  final String  motorMode;
  final String  hubStatus;
  final int     activeAlertCount;
  final bool    inletFlowDetected;
  /// Optional (hub M1+): when motorState last changed, cooldown length, fault text.
  final DateTime? motorStateSince;
  final int?      cooldownSeconds;
  final String?   faultReason;
  final DateTime? motorRunningSince;
  final double?   motorCurrentAmps;
  final bool      motorConfirmedRunning;
  final int?      rssi;
  final DateTime? lastSeenAt;
  final int       ugTankLevelPercent;
  final String    ugTankLevelValidity;

  bool get isOnline => hubStatus == 'online';

  bool get isStale {
    if (lastSeenAt == null) return true;
    return DateTime.now().difference(lastSeenAt!) >
        const Duration(minutes: 5);
  }

  String get levelLabel => switch (waterLevelPercent) {
    0        => 'Empty',
    <= 25    => 'Low',
    <= 50    => 'Half',
    <= 75    => 'Good',
    <= 99    => 'High',
    _        => 'Full',
  };

  factory DeviceStatusModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    return DeviceStatusModel(
      waterLevelPercent:    (d['waterLevelPercent']    as num?)?.toInt() ?? 0,
      levelValidity:        d['levelValidity']          as String? ?? 'unknown',
      motorState:           d['motorState']             as String? ?? 'unknown',
      motorMode:            d['motorMode']              as String? ?? 'auto',
      // Hub firmware writes hubOnline:bool — derive string status from it
      hubStatus:            (d['hubOnline'] as bool? ?? false) ? 'online' : 'offline',
      activeAlertCount:     (d['activeAlertCount']      as num?)?.toInt() ?? 0,
      inletFlowDetected:    d['inletFlowDetected']      as bool?   ?? false,
      motorRunningSince:    (d['motorRunningSince']     as Timestamp?)?.toDate(),
      motorCurrentAmps:     (d['motorCurrentAmps']      as num?)?.toDouble(),
      motorConfirmedRunning: d['motorConfirmedRunning'] as bool?   ?? false,
      // Hub firmware writes nodeRssi (LoRa) and wifiRssi separately
      rssi:                 (d['nodeRssi']               as num?)?.toInt(),
      lastSeenAt:           (d['lastSeenAt']            as Timestamp?)?.toDate(),
      ugTankLevelPercent:   (d['ugTankLevelPercent']    as num?)?.toInt() ?? 0,
      ugTankLevelValidity:   d['ugTankLevelValidity']   as String? ?? 'unknown',
      motorStateSince:      d['motorStateSince'] is Timestamp
          ? (d['motorStateSince'] as Timestamp).toDate() : null,
      cooldownSeconds:      (d['cooldownSeconds']       as num?)?.toInt(),
      faultReason:          d['faultReason']            as String?,
    );
  }
}
