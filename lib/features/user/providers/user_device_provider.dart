import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/device_model.dart';
import '../../../models/device_status_model.dart';
import '../../../models/device_config_model.dart';
import '../../../models/history_entry_model.dart';
import '../../../models/motor_log_model.dart';
import '../../../models/firmware_release_model.dart';
import '../../../models/link_test_model.dart';
import '../../../app_constants.dart';
import '../../../l10n/l10n.dart';

final _db = FirebaseFirestore.instance;

/// Latest hub firmware the super admin published (firmware/latest), null if none.
/// Compare with status.firmwareVersion: release.isNewerThan(status.firmwareVersion).
/// To update: send AppConstants.cmdOtaUpdate (motor must be off); follow
/// status.otaState / otaProgress / otaMessage (OtaState).
final latestFirmwareProvider = StreamProvider<FirmwareRelease?>((ref) {
  return _db
      .collection(AppConstants.colFirmware)
      .doc(AppConstants.docLatest)
      .snapshots()
      .map((s) => s.exists ? FirmwareRelease.fromFirestore(s) : null);
});

/// Current owner's first active device (used for single-device fallback).
final userDeviceProvider = StreamProvider<DeviceModel?>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value(null);
  return _db
      .collection(AppConstants.colDevices)
      .where('ownerId', isEqualTo: uid)
      .where('status',  isEqualTo: AppConstants.statusActive)
      .limit(1)
      .snapshots()
      .map((snap) => snap.docs.isEmpty
          ? null
          : DeviceModel.fromFirestore(snap.docs.first));
});

/// All active devices for the current owner — sorted by name in Dart.
final userDevicesProvider = StreamProvider<List<DeviceModel>>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value([]);
  return _db
      .collection(AppConstants.colDevices)
      .where('ownerId', isEqualTo: uid)
      .where('status',  isEqualTo: AppConstants.statusActive)
      .snapshots()
      .map((snap) {
        final list = snap.docs
            .map((d) => DeviceModel.fromFirestore(d))
            .toList();
        list.sort((a, b) =>
            a.deviceName.toLowerCase().compareTo(b.deviceName.toLowerCase()));
        return list;
      });
});

/// Live status — updated every 60s by hub.
final deviceStatusProvider =
    StreamProvider.family<DeviceStatusModel?, String>((ref, deviceId) {
  return _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colStatus)
      .doc(AppConstants.docCurrent)
      .snapshots()
      .map((snap) => snap.exists
          ? DeviceStatusModel.fromFirestore(snap)
          : null);
});

/// Device config — thresholds + operating mode + tank + levels + source.
final deviceConfigProvider =
    StreamProvider.family<DeviceConfigModel, String>((ref, deviceId) {
  return _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colConfig)
      .doc(AppConstants.docSettings)
      .snapshots()
      .map((snap) => snap.exists
          ? DeviceConfigModel.fromFirestore(snap)
          : DeviceConfigModel.defaults());
});

/// A node the hub heard during a scan (devices/{id}/discovery/{nodeId}).
class DiscoveredNode {
  const DiscoveredNode({required this.nodeId, this.rssi, required this.seenAt});
  final String   nodeId;
  final int?     rssi;
  final DateTime seenAt;
}

/// How long a scan result stays in the "Nodes found" list. A scan lasts 30 s.
const discoveredNodeMaxAge = Duration(minutes: 2);

/// Nodes worth offering to pair: heard in the last [discoveredNodeMaxAge],
/// never the node that is already paired, strongest signal first.
List<DiscoveredNode> pairableNodes(Iterable<Map<String, dynamic>> docs,
    {String? pairedNodeId, DateTime? now}) {
  final cutoff = (now ?? DateTime.now()).subtract(discoveredNodeMaxAge);
  final paired = pairedNodeId?.toUpperCase();
  final out = <DiscoveredNode>[];
  for (final d in docs) {
    final id = (d['nodeId'] as String?) ?? '';
    final t  = (d['seenAt'] as Timestamp?)?.toDate();
    if (id.isEmpty || t == null || !t.isAfter(cutoff)) continue;
    if (paired != null && id.toUpperCase() == paired) continue;
    out.add(DiscoveredNode(nodeId: id, rssi: (d['rssi'] as num?)?.toInt(), seenAt: t));
  }
  out.sort((a, b) => (b.rssi ?? -200).compareTo(a.rssi ?? -200));
  return out;
}

final _pairedNodeIdProvider =
    StreamProvider.autoDispose.family<String?, String>((ref, deviceId) => _db
        .collection(AppConstants.colDevices).doc(deviceId).snapshots()
        .map((d) => d.data()?['pairedNodeId'] as String?));

/// Live "Nodes found" list for the pairing card (see [pairableNodes]).
/// Pairing one while another node is paired REPLACES it (one node per hub):
/// the UI must ask "Replace node X?" first when device.pairedNodeId is set.
final pairableNodesProvider = StreamProvider.autoDispose
    .family<List<DiscoveredNode>, String>((ref, deviceId) {
  final paired = ref.watch(_pairedNodeIdProvider(deviceId)).valueOrNull;
  return _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection('discovery')
      .snapshots()
      .map((q) => pairableNodes(q.docs.map((d) => d.data()),
          pairedNodeId: paired));
});

/// Link check result (devices/{id}/linkTest/current). Idle when never run.
final linkTestProvider =
    StreamProvider.autoDispose.family<LinkTestModel, String>((ref, deviceId) => _db
        .collection(AppConstants.colDevices).doc(deviceId)
        .collection(AppConstants.colLinkTest).doc(AppConstants.docLinkTestCurrent)
        .snapshots()
        .map((s) => LinkTestModel.fromMap(s.data())));

/// Start the 60 s link check. Same command doc as the other hub commands;
/// returns the command doc id (watch it with commandStatusProvider).
Future<String> startLinkTest(String deviceId) =>
    sendMotorCommand(deviceId, AppConstants.cmdLinkTestStart);

/// Save full device config to Firestore.
Future<void> saveDeviceConfig(String deviceId, {
  required String   operatingMode,
  required int      minLevelPercent,
  required int      maxLevelPercent,
  required bool     motorEnabled,
  required int      cooldownMinutes,
  int?              tankCapacityLitres,
  List<int>?        levelPercentages,
  String?           sourceType,
  String?           sourceName,
  bool?             ugTankEnabled,
  int?              ugTankCapacityLitres,
  List<int>?        ugLevelPercentages,     // UG tank: 3 values, bottom/middle/top float
  int?              alertLowLevelPct,
  double?           alertMotorOverloadAmps,
  int?              alertOfflineMinutes,
  bool?             buzzerNodeOffline,      // hub fw 2.6.3: beep for node_offline
  int?              inletWaitSeconds,       // 0 = inlet rule off; else 10..1800 s
  int?              maxRunMinutes,          // 10..360 (hub fw 2.5.0)
  int?              noRiseMinutes,          // 0 = automatic; else 5..240 (hub fw 2.5.0)
  int?              startGraceSeconds,      // 0..20 (hub fw 2.5.0)
}) async {
  // Same checks as the hub (sanitizeConfig): a bad value is refused here with a
  // readable message instead of being silently ignored by the hub.
  if (minLevelPercent < 0 || minLevelPercent >= maxLevelPercent || maxLevelPercent > 100) {
    throw ArgumentError(l10nNow.deviceMotorLevelMustBelow);
  }
  if (alertMotorOverloadAmps != null &&
      (alertMotorOverloadAmps < DeviceConfigModel.overloadMinAmps ||
       alertMotorOverloadAmps > DeviceConfigModel.overloadMaxAmps)) {
    throw ArgumentError(l10nNow.deviceMotorOverloadMustBetween(
        '${DeviceConfigModel.overloadMinAmps}', DeviceConfigModel.overloadMaxAmps.toStringAsFixed(0)));
  }
  if (levelPercentages != null) {
    for (var i = 0; i < levelPercentages.length; i++) {
      final v = levelPercentages[i];
      if (v < 1 || v > 100 || (i > 0 && v <= levelPercentages[i - 1])) {
        throw ArgumentError(l10nNow.deviceTankLevelPercentagesMust);
      }
    }
  }
  final data = <String, dynamic>{
    'operatingMode':   operatingMode,
    'minLevelPercent': minLevelPercent,
    'maxLevelPercent': maxLevelPercent,
    'motorEnabled':    motorEnabled,
    'cooldownMinutes': cooldownMinutes < DeviceConfigModel.cooldownMinMinutes
        ? DeviceConfigModel.cooldownMinMinutes : cooldownMinutes,
    'configVersion':   FieldValue.increment(1),
    'updatedAt':       FieldValue.serverTimestamp(),
  };
  if (tankCapacityLitres != null)    data['tankCapacityLitres']    = tankCapacityLitres;
  if (levelPercentages != null) {
    data['levelPercentages'] = levelPercentages;
    data['levelCount']       = levelPercentages.length;
  }
  if (sourceType != null)            data['sourceType']            = sourceType;
  if (sourceName != null)            data['sourceName']            = sourceName;
  if (ugTankEnabled != null)           data['ugTankEnabled']           = ugTankEnabled;
  // UG floats belong to the UG tank source only: any other source turns UG
  // monitoring off, so an old setting can't show UG data or stop the motor.
  if (sourceType != null && sourceType != AppConstants.sourceUgTank) {
    data['ugTankEnabled'] = false;
  }
  if (ugTankCapacityLitres != null)    data['ugTankCapacityLitres']    = ugTankCapacityLitres;
  if (ugLevelPercentages != null && ugLevelPercentages.length == 3) {
    data['ugLevelPercentages'] = ugLevelPercentages;
  }
  if (alertLowLevelPct != null)        data['alertLowLevelPct']        = alertLowLevelPct;
  if (alertMotorOverloadAmps != null)  data['alertMotorOverloadAmps']  = alertMotorOverloadAmps;
  if (alertOfflineMinutes != null)     data['alertOfflineMinutes']     = alertOfflineMinutes;
  if (buzzerNodeOffline != null)       data['buzzerNodeOffline']       = buzzerNodeOffline;
  if (inletWaitSeconds != null) {
    data['inletWaitSeconds'] = inletWaitSeconds <= 0
        ? 0
        : inletWaitSeconds.clamp(DeviceConfigModel.inletWaitMinSeconds,
                                 DeviceConfigModel.inletWaitMaxSeconds);
  }
  if (maxRunMinutes != null) {
    data['maxRunMinutes'] = maxRunMinutes.clamp(DeviceConfigModel.maxRunMinMinutes,
                                                DeviceConfigModel.maxRunMaxMinutes);
  }
  if (noRiseMinutes != null) {
    data['noRiseMinutes'] = noRiseMinutes <= 0
        ? 0
        : noRiseMinutes.clamp(DeviceConfigModel.noRiseMinMinutes,
                              DeviceConfigModel.noRiseMaxMinutes);
  }
  if (startGraceSeconds != null) {
    data['startGraceSeconds'] = startGraceSeconds.clamp(0, DeviceConfigModel.startGraceMaxSeconds);
  }

  await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colConfig)
      .doc(AppConstants.docSettings)
      .set(data, SetOptions(merge: true));
}

/// Turn the hub's "tank node offline" beep on or off (hub fw 2.6.3+; older hubs
/// ignore the field and keep beeping). The alert itself is still raised.
/// Only this field + configVersion change, so a toggle can't touch other settings.
Future<void> setNodeOfflineBeep(String deviceId, bool on) => _db
    .collection(AppConstants.colDevices)
    .doc(deviceId)
    .collection(AppConstants.colConfig)
    .doc(AppConstants.docSettings)
    .set({
      'buzzerNodeOffline': on,
      'configVersion':     FieldValue.increment(1),
      'updatedAt':         FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

/// Motor health: the hub forgets the learned normal current and learns it
/// again over the next good runs (hub fw 2.6.0+; older hubs fail it as
/// "unknown command"). Returns the command id.
Future<String> resetMotorBaseline(String deviceId) =>
    sendMotorCommand(deviceId, AppConstants.cmdBaselineReset);

/// Send a motor command.
Future<String> sendMotorCommand(String deviceId, String commandType) async {
  final uid = FirebaseAuth.instance.currentUser?.uid ?? 'unknown';
  final ref = await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colCommands)
      .add({
    'commandType': commandType,
    'requestedBy': uid,
    'status':      AppConstants.cmdPending,
    'createdAt':   FieldValue.serverTimestamp(),
    'expiresAt':   Timestamp.fromDate(
        DateTime.now().add(
            const Duration(minutes: AppConstants.commandExpiryMin))),
  });
  return ref.id;
}

/// Streams a single command doc's status field for live feedback.
final commandStatusProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, ({String deviceId, String commandId})>(
        (ref, args) => _db
            .collection(AppConstants.colDevices)
            .doc(args.deviceId)
            .collection(AppConstants.colCommands)
            .doc(args.commandId)
            .snapshots()
            .map((s) => s.data()));

// ─── Daily stats ──────────────────────────────────────────────────────────────

class DailyStats {
  const DailyStats({
    required this.motorRunMinutes,
    required this.maxLevel,
    required this.minLevel,
    required this.validReadings,
    required this.totalReadings,
    this.levelGainedPct = 0,
    this.lastMotorStartTime,
  });

  final int      motorRunMinutes;    // approx motor-on minutes in last 24h
  final int      maxLevel;           // highest valid level % today
  final int      minLevel;           // lowest valid level % today
  final int      validReadings;
  final int      totalReadings;
  final int      levelGainedPct;     // net level rise attributed to motor
  final DateTime? lastMotorStartTime;

  static const DailyStats empty = DailyStats(
    motorRunMinutes: 0, maxLevel: 0, minLevel: 0,
    validReadings: 0, totalReadings: 0,
  );

  String get motorRunFormatted {
    if (motorRunMinutes == 0) return 'No activity';
    if (motorRunMinutes < 60) return '${motorRunMinutes}m';
    final h = motorRunMinutes ~/ 60;
    final m = motorRunMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

/// 24-hour stats derived from the history sub-collection.
/// Sampling: hub writes ~every 5 min → up to 288 docs/day.
final deviceDailyStatsProvider =
    FutureProvider.family<DailyStats, String>((ref, deviceId) async {
  final since = DateTime.now().subtract(const Duration(hours: 24));
  final snap = await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colHistory)
      .where('timestamp', isGreaterThan: Timestamp.fromDate(since))
      .orderBy('timestamp', descending: false)
      .limit(300)
      .get();

  if (snap.docs.isEmpty) return DailyStats.empty;

  final entries = snap.docs
      .map((d) => HistoryEntryModel.fromFirestore(
          d as DocumentSnapshot<Map<String, dynamic>>))
      .toList();

  // Motor run time: count "running" state entries × avg interval (5 min)
  final runningEntries =
      entries.where((e) => e.motorState == AppConstants.motorRunning).toList();
  final motorRunMinutes = runningEntries.length * 5;

  // Level range
  final valid = entries.where((e) => e.isValid).toList();
  final maxLevel = valid.isEmpty
      ? 0
      : valid.map((e) => e.waterLevelPercent).reduce(math.max);
  final minLevel = valid.isEmpty
      ? 0
      : valid.map((e) => e.waterLevelPercent).reduce(math.min);

  // Net level gain while motor was running (simple peak - trough during runs)
  int levelGainedPct = 0;
  if (runningEntries.isNotEmpty && valid.isNotEmpty) {
    // Before first motor-run vs after last motor-run
    final firstRunIdx = entries.indexOf(runningEntries.first);
    final lastRunIdx  = entries.indexOf(runningEntries.last);
    final beforeLevel = firstRunIdx > 0 && entries[firstRunIdx - 1].isValid
        ? entries[firstRunIdx - 1].waterLevelPercent : -1;
    final afterLevel  = lastRunIdx < entries.length - 1 &&
            entries[lastRunIdx + 1].isValid
        ? entries[lastRunIdx + 1].waterLevelPercent : -1;
    if (beforeLevel >= 0 && afterLevel >= 0 && afterLevel > beforeLevel) {
      levelGainedPct = afterLevel - beforeLevel;
    }
  }

  // Last time motor started
  DateTime? lastStart;
  for (int i = 1; i < entries.length; i++) {
    if (entries[i].motorState == AppConstants.motorRunning &&
        entries[i - 1].motorState != AppConstants.motorRunning) {
      lastStart = entries[i].timestamp;
    }
  }

  return DailyStats(
    motorRunMinutes:   motorRunMinutes,
    maxLevel:          maxLevel,
    minLevel:          minLevel,
    validReadings:     valid.length,
    totalReadings:     entries.length,
    levelGainedPct:    levelGainedPct,
    lastMotorStartTime: lastStart,
  );
});

// ─── Motor logs ───────────────────────────────────────────────────────────────

/// Last 30 motor-run records from the motorLogs sub-collection, newest first.
final motorLogsProvider =
    StreamProvider.family<List<MotorLogModel>, String>((ref, deviceId) {
  return _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colMotorLogs)
      .orderBy('startedAt', descending: true)
      .limit(30)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => MotorLogModel.fromFirestore(
              d as DocumentSnapshot<Map<String, dynamic>>))
          .toList());
});
