import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';

class DeviceModel {
  const DeviceModel({
    required this.deviceId,
    required this.ownerId,
    required this.deviceName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.location,
    this.hardwareId,
    this.configVersion = 1,
  });

  final String   deviceId;
  final String   ownerId;      // ← direct user UID, no customer layer
  final String   deviceName;
  final String?  location;
  final String?  hardwareId;
  final String   status;
  final int      configVersion;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive => status == AppConstants.statusActive;

  factory DeviceModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data()!;
    return DeviceModel(
      deviceId:      doc.id,
      ownerId:       d['ownerId']       as String? ?? '',
      deviceName:    d['deviceName']    as String? ?? 'My Tank',
      location:      d['location']      as String?,
      hardwareId:    d['hardwareId']    as String?,
      status:        d['status']        as String? ?? AppConstants.statusActive,
      configVersion: (d['configVersion'] as num?)?.toInt() ?? 1,
      createdAt:     (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt:     (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'ownerId':       ownerId,
    'deviceName':    deviceName,
    'location':      location,
    'hardwareId':    hardwareId,
    'status':        status,
    'configVersion': configVersion,
    'updatedAt':     FieldValue.serverTimestamp(),
  };
}
