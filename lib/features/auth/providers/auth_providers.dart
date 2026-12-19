import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_constants.dart';
import '../repositories/auth_repository.dart';

/// Where a signed-in user belongs, from their users/{uid} doc.
///   super_admin            → '/super-admin'
///   owner, status active   → '/home'   (missing status counts as active)
///   owner, any other status (pending | inactive | rejected) → '/account-status'
String routeForProfile(Map<String, dynamic>? profile) {
  final role   = profile?['role']   as String? ?? AppConstants.roleOwner;
  final status = profile?['status'] as String? ?? AppConstants.statusActive;
  if (role == AppConstants.roleSuperAdmin) return '/super-admin';
  return status == AppConstants.statusActive ? '/home' : '/account-status';
}

/// Live account status of the signed-in user (null = signed out / no doc).
/// The account-status screen watches this and forwards to '/home' when the
/// Super Admin approves (status becomes 'active').
final myProfileStreamProvider = StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return Stream.value(null);
  return ref.read(authRepositoryProvider).userProfileStream(user.uid);
});

// Raw Firebase auth stream
final firebaseAuthStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// User role after login
final userRoleProvider = StateProvider<String?>((ref) => null);

// Selected UI language — persists across the session ('EN' | 'मराठी' | 'हिन्दी')
final languageProvider = StateProvider<String>((ref) => 'EN');

// User display name
final userDisplayNameProvider = StateProvider<String?>((ref) => null);

// Login state notifier
final loginProvider = StateNotifierProvider<LoginNotifier, LoginState>((ref) {
  return LoginNotifier(ref.read(authRepositoryProvider));
});

class LoginState {
  const LoginState({
    this.isLoading = false,
    this.error,
    this.success = false,
  });
  final bool isLoading;
  final String? error;
  final bool success;

  LoginState copyWith({bool? isLoading, String? error, bool? success}) {
    return LoginState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      success: success ?? this.success,
    );
  }
}

class LoginNotifier extends StateNotifier<LoginState> {
  LoginNotifier(this._repo) : super(const LoginState());

  final AuthRepository _repo;

  Future<Map<String, dynamic>?> signIn(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final credential = await _repo.signIn(email, password);
      final uid = credential.user!.uid;
      final profile = await _repo.getUserProfile(uid);
      state = state.copyWith(isLoading: false, success: true);
      return profile;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return null;
    }
  }

  /// Owner sign-up → users/{uid} {role owner, status pending}. Returns true on
  /// success (user stays signed in; caller navigates to '/account-status').
  Future<bool> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repo.signUp(name: name, email: email, phone: phone, password: password);
      state = state.copyWith(isLoading: false, success: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repo.sendPasswordResetEmail(email);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  void clearError() => state = state.copyWith(error: null);
}
