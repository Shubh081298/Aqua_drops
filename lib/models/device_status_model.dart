import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';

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
    this.nodeSnr,
    this.lastSeenAt,
    this.ugTankLevelPercent    = 0,
    this.ugTankLevelValidity   = 'unknown',
    this.motorStateSince,
    this.cooldownSeconds,
    this.faultReason,
    this.motorPhases = 1,
    this.ctAmps      = const [],
    this.scanActive  = false,
    this.nodePaired,
    this.firmwareVersion  = '',
    this.otaState         = '',
    this.otaProgress      = 0,
    this.otaTargetVersion = '',
    this.otaMessage       = '',
    this.highestFloatSeen,
    this.motorHealth = 'unknown',
    this.motorHealthReason = '',
    this.currentImbalancePct,
    this.runCurrentVsBaselinePct,
    this.baselineAmps,
    this.baselineAmpsPhases = const [],
    this.baselineRunsLearned = 0,
    this.inletWetSince,
    this.fillMinutesPerPercent,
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
  /// 1 or 3 (owner's motor type). ctAmps has one value per phase.
  final int          motorPhases;
  final List<double> ctAmps;
  final bool         scanActive;
  final bool?        nodePaired;
  final DateTime? motorRunningSince;
  final double?   motorCurrentAmps;
  final bool      motorConfirmedRunning;
  final int?      rssi;
  final double?   nodeSnr;     // LoRa SNR in dB of the node's last packet (hub fw 2.6.1+)
  final DateTime? lastSeenAt;
  final int       ugTankLevelPercent;
  final String    ugTankLevelValidity;
  /// Hub firmware version + OTA progress/result (see FirmwareRelease / OtaState).
  final String    firmwareVersion;
  final String    otaState;
  final int       otaProgress;        // 0..100 while downloading
  final String    otaTargetVersion;
  final String    otaMessage;         // failure / rollback reason

  /// Hub fw 2.5.1+: highest tank float (1–4) the hub has ever seen wet since the
  /// node was paired (0 = none yet). null = older hub firmware (field missing).
  /// The node cannot report how many floats are fitted (an unconnected float input
  /// reads the same as a dry float), so this is what has actually been seen.
  final int?      highestFloatSeen;

  /// Hub fw 2.6.0+ motor health (advice only — the hub trips on its own).
  /// 'good' | 'watch' | 'service' | 'unknown' ('unknown' also for older hubs).
  final String    motorHealth;
  /// Short plain-English reason, e.g. "Running current rising, check pump or bearings".
  final String    motorHealthReason;
  /// 3-phase only: (max − avg) / avg × 100 — live while running, else the last run.
  final double?   currentImbalancePct;
  /// Running amps ÷ baseline × 100 — live while running, else the last run.
  final double?   runCurrentVsBaselinePct;
  /// Learned normal running current (phase average). null until the first good run.
  final double?   baselineAmps;
  /// 3-phase: learned current per phase [L1, L2, L3]; empty otherwise.
  final List<double> baselineAmpsPhases;
  /// Good runs learned into the baseline (0–5). Health is 'unknown' below 3.
  final int       baselineRunsLearned;
  /// Hub fw 2.7.0+: when water reached the tank inlet in the current run (the
  /// inlet went dry → wet while the motor runs with valid node data). null when
  /// the motor is off, the inlet is dry, the node data is not valid, or the hub is older.
  final DateTime? inletWetSince;
  /// Hub fw 2.7.0+: learned fill speed in minutes per level %. null until the
  /// hub has timed one whole float step (and on older hubs).
  final double?   fillMinutesPerPercent;

  /// Number of the lowest float the level settings need that has never been seen
  /// wet, or null when all needed floats have been seen (or the hub is too old).
  /// [levelCount] = DeviceConfigModel.levelCount (the node has at most 4 floats).
  /// Use it as a soft hint ("float N has not been wet yet — if the tank has been
  /// full since pairing, check its wiring"), not an error: right after pairing
  /// nothing has been seen yet.
  int? floatNotSeen(int levelCount) {
    final seen = highestFloatSeen;
    if (seen == null) return null;
    final needed = levelCount.clamp(1, 4);
    return seen < needed ? seen + 1 : null;
  }

  /// Online = hub says so AND it wrote a heartbeat in the last 45 s.
  bool get isOnline =>
      hubStatus == 'online' &&
      lastSeenAt != null &&
      DateTime.now().difference(lastSeenAt!) <= const Duration(seconds: 45);

  /// Tank node signal: AppConstants.signalGood / signalOk / signalWeak /
  /// signalNone. None = no paired node, or the hub heard nothing for 60 s
  /// (levelValidity "stale"); the last dBm is then out of date.
  String get nodeSignal {
    if (nodePaired != true || rssi == null ||
        levelValidity == AppConstants.levelStale) {
      return AppConstants.signalNone;
    }
    return signalQuality(rssi!, nodeSnr);
  }

  /// Rating for one reading. The link is SF7 / 125 kHz: the radio loses
  /// packets near -123 dBm or SNR -7.5 dB, so these leave a margin. The worse
  /// of RSSI and SNR wins; SNR is skipped when the hub doesn't send it (< 2.6.1).
  static String signalQuality(int rssi, double? snr) {
    int grade(num v, num good, num ok) => v >= good ? 2 : v >= ok ? 1 : 0;
    var g = grade(rssi, -90, -105);
    if (snr != null) {
      final s = grade(snr, 5, 0);
      if (s < g) g = s;
    }
    return const [AppConstants.signalWeak, AppConstants.signalOk,
                  AppConstants.signalGood][g];
  }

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
  ) => DeviceStatusModel.fromMap(doc.data() ?? {});

  /// Parses a status/current map (fields missing on older hubs → defaults / null).
  factory DeviceStatusModel.fromMap(Map<String, dynamic> d) {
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
      nodeSnr:              (d['nodeSnr']                as num?)?.toDouble(),
      lastSeenAt:           (d['lastSeenAt']            as Timestamp?)?.toDate(),
      ugTankLevelPercent:   (d['ugTankLevelPercent']    as num?)?.toInt() ?? 0,
      ugTankLevelValidity:   d['ugTankLevelValidity']   as String? ?? 'unknown',
      motorStateSince:      d['motorStateSince'] is Timestamp
          ? (d['motorStateSince'] as Timestamp).toDate() : null,
      cooldownSeconds:      (d['cooldownSeconds']       as num?)?.toInt(),
      faultReason:          d['faultReason']            as String?,
      motorPhases:          ((d['motorPhases'] as num?)?.toInt() ?? 1) == 3 ? 3 : 1,
      ctAmps:               ((d['ctAmps'] as List?) ?? const [])
          .map((e) => (e as num).toDouble()).toList(),
      scanActive:           d['scanActive']             as bool?   ?? false,
      nodePaired:           d['nodePaired']             as bool?,
      firmwareVersion:      d['firmwareVersion']        as String? ?? '',
      otaState:             d['otaState']               as String? ?? '',
      otaProgress:          (d['otaProgress']           as num?)?.toInt() ?? 0,
      otaTargetVersion:     d['otaTargetVersion']       as String? ?? '',
      otaMessage:           d['otaMessage']             as String? ?? '',
      highestFloatSeen:     (d['highestFloatSeen']      as num?)?.toInt(),
      motorHealth:          d['motorHealth']            as String? ?? 'unknown',
      motorHealthReason:    d['motorHealthReason']      as String? ?? '',
      currentImbalancePct:  (d['currentImbalancePct']   as num?)?.toDouble(),
      runCurrentVsBaselinePct: (d['runCurrentVsBaselinePct'] as num?)?.toDouble(),
      baselineAmps:         (d['baselineAmps']          as num?)?.toDouble(),
      baselineAmpsPhases:   ((d['baselineAmpsPhases'] as List?) ?? const [])
          .map((e) => (e as num).toDouble()).toList(),
      baselineRunsLearned:  (d['baselineRunsLearned']   as num?)?.toInt() ?? 0,
      inletWetSince:        (d['inletWetSince'] is Timestamp)
          ? (d['inletWetSince'] as Timestamp).toDate() : null,
      fillMinutesPerPercent: (d['fillMinutesPerPercent'] as num?)?.toDouble(),
    );
  }
}
