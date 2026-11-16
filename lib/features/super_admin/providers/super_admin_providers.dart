import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app_constants.dart';

final _db = FirebaseFirestore.instance;

final totalOwnersProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colUsers)
        .where('role', isEqualTo: AppConstants.roleOwner)
        .snapshots().map((s) => s.size));

final totalDevicesProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colDevices).snapshots().map((s) => s.size));

final onlineDevicesProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colDevices)
        .where('hubStatus', isEqualTo: 'online')
        .snapshots().map((s) => s.size));

final activeAlertsProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colDevices).snapshots().asyncMap((snap) async {
      int total = 0;
      for (final doc in snap.docs) {
        final s = await _db.collection(AppConstants.colDevices).doc(doc.id)
            .collection(AppConstants.colStatus).doc(AppConstants.docCurrent).get();
        total += (s.data()?['activeAlertCount'] as num?)?.toInt() ?? 0;
      }
      return total;
    }));

/// Devices for a specific owner — used in the owner card expansion.
final ownerDevicesProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, ownerId) =>
        _db.collection(AppConstants.colDevices)
            .where('ownerId', isEqualTo: ownerId)
            .snapshots()
            .map((s) => s.docs
                .map((d) => {'id': d.id, ...d.data()}).toList()));

final allOwnersProvider = StreamProvider<List<Map<String, dynamic>>>((ref) =>
    _db.collection(AppConstants.colUsers)
        .where('role', isEqualTo: AppConstants.roleOwner)
        .snapshots()
        .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList()));

final ownerSearchProvider = StateProvider<String>((ref) => '');

final filteredOwnersProvider =
    Provider<AsyncValue<List<Map<String, dynamic>>>>((ref) {
  final q  = ref.watch(ownerSearchProvider).toLowerCase();
  final all = ref.watch(allOwnersProvider);
  if (q.isEmpty) return all;
  return all.whenData((list) => list.where((o) {
    final name  = (o['name']  as String? ?? '').toLowerCase();
    final email = (o['email'] as String? ?? '').toLowerCase();
    return name.contains(q) || email.contains(q);
  }).toList());
});

/// Current super admin's Firestore profile (uid from FirebaseAuth).
final currentUserProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return null;
  final snap = await _db.collection(AppConstants.colUsers).doc(uid).get();
  return snap.exists ? {'id': snap.id, ...snap.data()!} : null;
});

/// All users (all roles) — for super admin Users tab.
final allUsersStreamProvider = StreamProvider<List<Map<String, dynamic>>>((ref) =>
    _db.collection(AppConstants.colUsers)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList()));

/// Count of inactive devices.
final inactiveDevicesProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colDevices)
        .where('status', isEqualTo: AppConstants.statusInactive)
        .snapshots().map((s) => s.size));

/// Cross-device alert stream via collection group — newest first, limit 100.
/// Requires a Firestore collection group index on 'alerts' (createdAt desc).
final allAlertsStreamProvider = StreamProvider<List<Map<String, dynamic>>>((ref) =>
    _db.collectionGroup(AppConstants.colAlerts)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map((d) {
          final deviceId = d.reference.parent.parent?.id ?? '';
          return {'id': d.id, 'deviceId': deviceId, ...d.data()};
        }).toList()));

/// All devices across all owners — for super admin Devices tab.
final allDevicesStreamProvider = StreamProvider<List<Map<String, dynamic>>>((ref) =>
    _db.collection(AppConstants.colDevices)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList()));

/// Toggle a device active / inactive.
Future<void> toggleDeviceStatus(String deviceId, String current) async {
  final next = current == AppConstants.statusActive
      ? AppConstants.statusInactive : AppConstants.statusActive;
  await _db.collection(AppConstants.colDevices).doc(deviceId).update({
    'status':    next,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}

// ── Add Owner + Device notifier ──────────────────────────────────────────────
final addOwnerProvider =
    StateNotifierProvider<AddOwnerNotifier, AddOwnerState>((ref) =>
        AddOwnerNotifier());

class AddOwnerState {
  const AddOwnerState({this.isLoading = false, this.error, this.success = false});
  final bool isLoading; final String? error; final bool success;
  AddOwnerState copyWith({bool? isLoading, String? error, bool? success}) =>
      AddOwnerState(
        isLoading: isLoading ?? this.isLoading,
        error: error,
        success: success ?? this.success,
      );
}

class AddOwnerNotifier extends StateNotifier<AddOwnerState> {
  AddOwnerNotifier() : super(const AddOwnerState());

  /// Creates a user doc with role=owner.
  /// Firebase Auth account must be created separately (Firebase Console / Admin SDK).
  Future<bool> addOwner({
    required String uid,   // Firebase Auth UID — entered by super admin
    required String name,
    required String email,
    String? phone,
  }) async {
    state = state.copyWith(isLoading: true, error: null, success: false);
    try {
      await _db.collection(AppConstants.colUsers).doc(uid).set({
        'name':      name.trim(),
        'email':     email.trim(),
        'phone':     phone?.trim(),
        'role':      AppConstants.roleOwner,
        'status':    AppConstants.statusActive,
        'language':  'en',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      state = state.copyWith(isLoading: false, success: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  /// Adds a device and assigns it to an owner.
  Future<bool> addDevice({
    required String ownerId,
    required String deviceName,
    required String location,
    required String hardwareId,
    required String operatingMode,
    required int    minLevel,
    required int    maxLevel,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final ref = await _db.collection(AppConstants.colDevices).add({
        'ownerId':    ownerId,
        'deviceName': deviceName.trim(),
        'location':   location.trim(),
        'hardwareId': hardwareId.trim(),
        'status':     AppConstants.statusActive,
        'configVersion': 1,
        'createdAt':  FieldValue.serverTimestamp(),
        'updatedAt':  FieldValue.serverTimestamp(),
      });
      // Write default config
      await ref.collection(AppConstants.colConfig)
          .doc(AppConstants.docSettings).set({
        'operatingMode':   operatingMode,
        'minLevelPercent': minLevel,
        'maxLevelPercent': maxLevel,
        'motorEnabled':    true,
        'cooldownMinutes': AppConstants.defaultCooldownMin,
        'configVersion':   1,
        'updatedAt':       FieldValue.serverTimestamp(),
      });
      state = state.copyWith(isLoading: false, success: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<bool> toggleOwnerStatus(String uid, String current) async {
    final next = current == AppConstants.statusActive
        ? AppConstants.statusInactive : AppConstants.statusActive;
    try {
      await _db.collection(AppConstants.colUsers).doc(uid)
          .update({'status': next, 'updatedAt': FieldValue.serverTimestamp()});
      return true;
    } catch (_) { return false; }
  }

  void reset() => state = const AddOwnerState();
}
