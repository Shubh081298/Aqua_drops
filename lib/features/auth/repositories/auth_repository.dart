import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../services/notification_service.dart';
import '../../../l10n/locale_controller.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

class AuthRepository {
  AuthRepository({required this.auth, required this.firestore});

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  Stream<User?> get authStateChanges => auth.authStateChanges();

  Future<UserCredential> signIn(String email, String password) async {
    try {
      return await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    }
  }

  /// Owner self-registration. Creates the Auth user, then users/{uid} with
  /// role 'owner' and status 'pending' (Super Admin approves later).
  /// The user stays signed in.
  Future<UserCredential> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final UserCredential cred;
    try {
      cred = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapSignUpError(e);
    }
    try {
      await firestore.collection('users').doc(cred.user!.uid).set({
        'name':      name.trim(),
        'email':     email.trim(),
        'phone':     phone.trim(),
        'role':      'owner',
        'status':    'pending',
        'language':  LocaleController.instance.code,   // picked on the login screen
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Profile write failed → remove the half-created account so the email
      // can be used again.
      await cred.user?.delete().catchError((_) {});
      throw 'Could not create your account. Please try again.';
    }
    return cred;
  }

  /// Live users/{uid} (for the account-status screen to react to approval).
  Stream<Map<String, dynamic>?> userProfileStream(String uid) => firestore
      .collection('users').doc(uid).snapshots()
      .map((d) => d.exists ? d.data() : null);

  Future<void> signOut() async {
    await NotificationService.clearTokenForSignOut();   // this phone stops getting my alerts
    await auth.signOut();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    }
  }

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await firestore.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return doc.data();
  }

  String _mapSignUpError(FirebaseAuthException e) {
    return switch (e.code) {
      'email-already-in-use'   => 'An account with this email already exists. Please sign in.',
      'weak-password'          => 'Password is too weak. Use at least 6 characters.',
      'invalid-email'          => 'Please enter a valid email address.',
      'operation-not-allowed'  => 'Sign-up is not enabled. Please contact support.',
      'network-request-failed' => 'No internet connection. Please try again.',
      _                        => 'Sign up failed. Please try again.',
    };
  }

  String _mapFirebaseError(FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found'    => 'No account found with this email.',
      'wrong-password'    => 'Incorrect password.',
      'invalid-email'     => 'Please enter a valid email address.',
      'user-disabled'     => 'This account has been disabled.',
      'too-many-requests' => 'Too many attempts. Please try again later.',
      'invalid-credential'=> 'Invalid email or password.',
      _                   => 'Sign in failed. Please try again.',
    };
  }
}
