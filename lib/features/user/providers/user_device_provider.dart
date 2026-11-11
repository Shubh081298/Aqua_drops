import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/device_model.dart';
import '../../../models/device_status_model.dart';
import '../../../models/device_config_model.dart';
import '../../../app_constants.dart';

final _db = FirebaseFirestore.instance;

/// Current owner's first active device — query by ownerId directly (no customer lookup).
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
}) async {
  final data = <String, dynamic>{
    'operatingMode':   operatingMode,
    'minLevelPercent': minLevelPercent,
    'maxLevelPercent': maxLevelPercent,
    'motorEnabled':    motorEnabled,
    'cooldownMinutes': cooldownMinutes,
    'configVersion':   FieldValue.increment(1),
    'updatedAt':       FieldValue.serverTimestamp(),
  };
  if (tankCapacityLitres != null) data['tankCapacityLitres'] = tankCapacityLitres;
  if (levelPercentages != null) {
    data['levelPercentages'] = levelPercentages;
    data['levelCount']       = levelPercentages.length;
  }
  if (sourceType != null) data['sourceType'] = sourceType;
  if (sourceName != null) data['sourceName'] = sourceName;

  await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colConfig)
      .doc(AppConstants.docSettings)
      .set(data, SetOptions(merge: true));
}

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
