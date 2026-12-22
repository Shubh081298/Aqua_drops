import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app_constants.dart';
import '../../user/providers/user_device_provider.dart' show deviceStatusProvider;

final _db = FirebaseFirestore.instance;

final totalOwnersProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colUsers)
        .where('role', isEqualTo: AppConstants.roleOwner)
        .snapshots().map((s) => s.size));

final totalDevicesProvider = StreamProvider<int>((ref) =>
    _db.collection(AppConstants.colDevices).snapshots().map((s) => s.size));

/// Ticks every 15 s so "online" (a heartbeat in the last 45 s) turns false on
/// its own when a hub loses power: its status doc then never changes again.
final onlineClockProvider = StreamProvider<DateTime>((ref) =>
    Stream.periodic(const Duration(seconds: 15), (_) => DateTime.now()));

/// A hub is online only if it wrote status/current in the last 45 s
/// (DeviceStatusModel.isOnline, same rule as the owner dashboard).
/// devices/{id}.hubOnline is NOT used: it stays true after a power cut.
final hubOnlineProvider = Provider.family<bool, String>((ref, deviceId) {
  ref.watch(onlineClockProvider);
  final s = ref.watch(deviceStatusProvider(deviceId)).valueOrNull;
  return s != null && s.isOnline;
});

/// All device ids (for the online count).
final allDeviceIdsProvider = StreamProvider<List<String>>((ref) =>
    _db.collection(AppConstants.colDevices)
        .snapshots().map((s) => s.docs.map((d) => d.id).toList()));

/// Number of hubs online right now (heartbeat rule, see [hubOnlineProvider]).
final onlineDevicesProvider = Provider<AsyncValue<int>>((ref) =>
    ref.watch(allDeviceIdsProvider).whenData(
        (ids) => ids.where((id) => ref.watch(hubOnlineProvider(id))).length));

/// Active alert count — single collection-group query instead of N+1 reads.
final activeAlertsProvider = StreamProvider<int>((ref) =>
    _db.collectionGroup(AppConstants.colAlerts)
        .where('status', isEqualTo: AppConstants.alertActive)
        .snapshots()
        .map((s) => s.size));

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
    // No server-side orderBy: Firestore would drop docs missing 'createdAt'
    // (hubs registered by older firmware only have 'registeredAt').
    _db.collection(AppConstants.colDevices)
        .snapshots()
        .map((s) {
          DateTime ts(Map<String, dynamic> m) =>
              ((m['createdAt'] ?? m['registeredAt']) as Timestamp?)?.toDate() ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final list = s.docs.map((d) => {'id': d.id, ...d.data()}).toList();
          list.sort((a, b) => ts(b).compareTo(ts(a)));
          return list;
        }));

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

// ── Create User notifier (admin creates user without signing out) ─────────────
final createUserProvider =
    StateNotifierProvider.autoDispose<CreateUserNotifier, CreateUserState>(
        (ref) => CreateUserNotifier());

class CreateUserState {
  const CreateUserState({
    this.isLoading = false,
    this.error,
    this.success = false,
  });
  final bool    isLoading;
  final String? error;
  final bool    success;

  CreateUserState copyWith({bool? isLoading, String? error, bool? success}) =>
      CreateUserState(
        isLoading: isLoading ?? this.isLoading,
        error:     error,
        success:   success ?? this.success,
      );
}

class CreateUserNotifier extends StateNotifier<CreateUserState> {
  CreateUserNotifier() : super(const CreateUserState());

  static const _tempAppName = '_adminCreateUser';

  /// Creates a Firebase Auth account WITHOUT signing out the current admin,
  /// then writes the Firestore user document.
  Future<bool> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    String? phone,
  }) async {
    state = state.copyWith(isLoading: true, error: null, success: false);
    FirebaseApp? tempApp;
    try {
      // Use a secondary Firebase app instance so the admin stays signed in.
      try {
        tempApp = await Firebase.initializeApp(
          name: _tempAppName,
          options: Firebase.app().options,
        );
      } catch (_) {
        // App already exists from a previous failed cleanup — reuse it.
        tempApp = Firebase.app(_tempAppName);
      }

      final tempAuth = FirebaseAuth.instanceFor(app: tempApp);
      final cred = await tempAuth.createUserWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final uid = cred.user!.uid;

      // Write the Firestore profile document.
      await _db.collection(AppConstants.colUsers).doc(uid).set({
        'name':      name.trim(),
        'email':     email.trim().toLowerCase(),
        'phone':     phone?.trim(),
        'role':      role,
        'status':    AppConstants.statusActive,
        'language':  'en',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      state = state.copyWith(isLoading: false, success: true);
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(isLoading: false, error: _authError(e.code));
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    } finally {
      // Always delete the secondary app.
      await tempApp?.delete().catchError((_) {});
    }
  }

  /// Updates name and phone of an existing user document.
  Future<bool> updateUser(
    String uid, {
    required String name,
    String? phone,
  }) async {
    try {
      await _db.collection(AppConstants.colUsers).doc(uid).update({
        'name':      name.trim(),
        'phone':     phone?.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggles a user's status between active and inactive.
  Future<bool> toggleStatus(String uid, String current) async {
    final next = current == AppConstants.statusActive
        ? AppConstants.statusInactive
        : AppConstants.statusActive;
    try {
      await _db.collection(AppConstants.colUsers).doc(uid).update({
        'status':    next,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _authError(String code) => switch (code) {
    'email-already-in-use' => 'This email is already in use.',
    'invalid-email'        => 'Invalid email address.',
    'weak-password'        => 'Password must be at least 6 characters.',
    _                      => 'Failed to create user ($code).',
  };

  void reset() => state = const CreateUserState();
}
