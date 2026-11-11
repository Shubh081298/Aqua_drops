import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/alert_model.dart';
import '../../../app_constants.dart';

final _db = FirebaseFirestore.instance;

/// Live stream of all alerts for a device, newest first.
final deviceAlertsProvider =
    StreamProvider.family<List<AlertModel>, String>((ref, deviceId) {
  return _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colAlerts)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => AlertModel.fromFirestore(
              d as DocumentSnapshot<Map<String, dynamic>>, deviceId))
          .toList());
});

Future<void> acknowledgeAlert(String deviceId, String alertId) async {
  await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colAlerts)
      .doc(alertId)
      .update({
    'status':          AppConstants.alertAcknowledged,
    'acknowledgedAt':  FieldValue.serverTimestamp(),
  });
}

Future<void> resolveAlert(String deviceId, String alertId) async {
  await _db
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colAlerts)
      .doc(alertId)
      .update({
    'status':     AppConstants.alertResolved,
    'resolvedAt': FieldValue.serverTimestamp(),
  });
}
