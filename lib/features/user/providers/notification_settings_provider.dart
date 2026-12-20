import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_constants.dart';

/// Phone push switches of the signed-in user (users/{uid}).
///   notifyEnabled: bool             — master switch, default true
///   notifyTypes:   `Map<String, bool>` — per alert type, a missing key = true
/// Keys: AppConstants.pushAlertTypes. Read by the Cloud Function onAlertCreated.
class NotificationSettings {
  const NotificationSettings({this.enabled = true, this.types = const {}});
  final bool enabled;
  final Map<String, bool> types;

  /// Is [alertType] switched on (ignores the master switch)?
  bool isOn(String alertType) => types[alertType] ?? true;
}

final notificationSettingsProvider = StreamProvider<NotificationSettings>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value(const NotificationSettings());
  return FirebaseFirestore.instance
      .collection(AppConstants.colUsers)
      .doc(uid)
      .snapshots()
      .map((s) {
    final d = s.data() ?? const {};
    final raw = d['notifyTypes'];
    final types = <String, bool>{};
    if (raw is Map) {
      raw.forEach((k, v) { if (k is String && v is bool) types[k] = v; });
    }
    return NotificationSettings(enabled: d['notifyEnabled'] as bool? ?? true, types: types);
  });
});

DocumentReference<Map<String, dynamic>> _myDoc() => FirebaseFirestore.instance
    .collection(AppConstants.colUsers)
    .doc(FirebaseAuth.instance.currentUser!.uid);

/// Master switch for phone alerts.
Future<void> setNotifyEnabled(bool on) =>
    _myDoc().set({'notifyEnabled': on}, SetOptions(merge: true));

/// One alert type on/off (merges into notifyTypes, other keys kept).
Future<void> setNotifyType(String alertType, bool on) =>
    _myDoc().set({'notifyTypes': {alertType: on}}, SetOptions(merge: true));
