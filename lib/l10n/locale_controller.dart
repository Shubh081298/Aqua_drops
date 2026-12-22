import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_constants.dart';

/// App language: 'en' (default), 'mr' or 'hi'.
///
/// Saved on the user's account (users/{uid}.language) and cached on this
/// device, so the login screen and the app start in the right language before
/// the user doc has loaded. Once signed in, the account's value wins.
class LocaleController extends ChangeNotifier {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const supported = ['en', 'mr', 'hi'];

  /// Shown in the picker, always in their own script.
  static const names = {'en': 'English', 'mr': 'मराठी', 'hi': 'हिंदी'};

  static const _prefsKey = 'app_language';

  String _code = 'en';
  String get code => _code;
  Locale get locale => Locale(_code);

  StreamSubscription<User?>? _authSub;

  /// Read the cached language. Call before runApp.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _code = normalizeLanguage(p.getString(_prefsKey));
    } catch (_) {
      _code = 'en';
    }
  }

  /// The user picked a language: apply it, cache it, and save it on the
  /// account when signed in.
  Future<void> set(String code) async {
    final c = normalizeLanguage(code);
    await _apply(c);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await FirebaseFirestore.instance
            .collection(AppConstants.colUsers)
            .doc(uid)
            .update({'language': c});
      } catch (_) {
        // Offline / no doc yet: the cached value is used and synced on the
        // next sign-in.
      }
    }
  }

  /// Follow the signed-in account: its saved language wins; an account
  /// without one gets the language picked on this device.
  void startAccountSync() {
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((u) async {
      if (u == null) return;
      try {
        final ref = FirebaseFirestore.instance
            .collection(AppConstants.colUsers)
            .doc(u.uid);
        final snap = await ref.get();
        if (!snap.exists) return;
        final saved = snap.data()?['language'] as String?;
        if (saved == null || !supported.contains(saved)) {
          await ref.update({'language': _code});
        } else if (saved != _code) {
          await _apply(saved);
        }
      } catch (_) {/* keep the cached language */}
    });
  }

  Future<void> _apply(String c) async {
    if (c != _code) {
      _code = c;
      notifyListeners();
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefsKey, c);
    } catch (_) {}
  }
}

/// 'mr' / 'hi' / 'en'; anything else (null, old 'EN', unknown) → 'en'.
String normalizeLanguage(String? v) {
  final c = (v ?? '').trim().toLowerCase();
  return LocaleController.supported.contains(c) ? c : 'en';
}

/// Riverpod handle on the app language (same object as LocaleController.instance).
final localeProvider =
    ChangeNotifierProvider<LocaleController>((ref) => LocaleController.instance);

/// Letter spacing that is safe for every language. Extra or negative spacing
/// pulls Devanagari letters apart (the joined strokes break), so any language
/// other than English gets 0.
double ls(double english) =>
    LocaleController.instance.code == 'en' ? english : 0;
