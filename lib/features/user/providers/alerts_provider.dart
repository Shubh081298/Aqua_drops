import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/alert_model.dart';
import '../../../app_constants.dart';
import '../../../l10n/l10n.dart';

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

/// Max writes in one batch (Firestore allows 500; keep a margin).
const int clearBatchSize = 400;

CollectionReference<Map<String, dynamic>> _alerts(String deviceId) => _db
    .collection(AppConstants.colDevices)
    .doc(deviceId)
    .collection(AppConstants.colAlerts);

Map<String, dynamic> _clearFields() => {
      'clearedByOwner': true,
      'clearedAt':      FieldValue.serverTimestamp(),
    };

/// Hide one alert from the owner's Alerts list. The doc is NOT deleted
/// (history, super admin). Only a resolved alert can be cleared: anything
/// else throws ArgumentError. Rules allow the owner to change only
/// clearedByOwner + clearedAt, and only on a resolved alert.
Future<void> clearAlert(String deviceId, String alertId) async {
  final ref  = _alerts(deviceId).doc(alertId);
  final snap = await ref.get();
  if (!snap.exists) throw ArgumentError(l10nNow.alertsErrorAlertNotFound);
  final status = snap.data()?['status'] as String?;
  if (status != AppConstants.alertResolved) {
    throw ArgumentError(l10nNow.alertsErrorOnlyResolvedAlertsCan);
  }
  if (snap.data()?['clearedByOwner'] == true) return;
  await ref.update(_clearFields());
}

/// Clear every resolved alert that is not cleared yet. Batched writes of at
/// most [clearBatchSize]. Returns how many alerts were cleared.
Future<int> clearResolvedAlerts(String deviceId) async {
  final q = await _alerts(deviceId)
      .where('status', isEqualTo: AppConstants.alertResolved)
      .get();
  final refs = alertsToClear(q.docs.map((d) => (d.reference, d.data())))
      .toList();
  for (var i = 0; i < refs.length; i += clearBatchSize) {
    final batch = _db.batch();
    for (final r in refs.skip(i).take(clearBatchSize)) {
      batch.update(r, _clearFields());
    }
    await batch.commit();
  }
  return refs.length;
}

/// Which docs [clearResolvedAlerts] touches: resolved and not cleared yet.
/// (A missing clearedByOwner can't be queried, so this filters client-side.)
Iterable<T> alertsToClear<T>(Iterable<(T, Map<String, dynamic>)> docs) => docs
    .where((e) =>
        e.$2['status'] == AppConstants.alertResolved &&
        e.$2['clearedByOwner'] != true)
    .map((e) => e.$1);
