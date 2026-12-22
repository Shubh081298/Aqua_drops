import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../app_constants.dart';
import '../l10n/l10n.dart';

/// A tapped alert notification: open the Alerts tab of [deviceId].
@immutable
class AlertTap {
  const AlertTap({required this.deviceId, this.alertId = '', this.alertType = ''});
  final String deviceId;
  final String alertId;
  final String alertType;
}

/// FCM token registration, foreground messages, and notification taps.
///
/// Pushes come from the Cloud Function onAlertCreated (functions/index.js) on
/// Android channel "alerts" (created in MainActivity.kt).
class NotificationService {
  NotificationService._();

  static final _fcm = FirebaseMessaging.instance;
  static final _db  = FirebaseFirestore.instance;

  /// Set when the user taps an alert notification (app in background, or
  /// started from the tap). The owner dashboard listens, switches to that
  /// device's Alerts tab, then calls [consumeAlertTap].
  static final ValueNotifier<AlertTap?> pendingAlertTap = ValueNotifier(null);

  static void consumeAlertTap() => pendingAlertTap.value = null;

  static String? _token;

  /// Call once from main() after Firebase.initializeApp().
  static Future<void> init({GlobalKey<ScaffoldMessengerState>? messengerKey}) async {
    // Notifications are optional: a blocked permission or a token error must
    // never stop the app from starting (main() awaits this before runApp).
    try {
      // iOS / web / Android 13+: asks for the notification permission.
      await _fcm.requestPermission(alert: true, badge: true, sound: true);

      _fcm.onTokenRefresh.listen((t) { _token = t; _saveToken(t); });
      _token = await _fcm.getToken();
      if (_token != null) await _saveToken(_token!);

      // The token was fetched before sign-in, or the user changed: save it
      // to whoever signs in.
      FirebaseAuth.instance.authStateChanges().listen((user) {
        final t = _token;
        if (user != null && t != null) _saveToken(t);
      });

      // Taps: app in the background → onMessageOpenedApp; app was closed →
      // getInitialMessage.
      FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
      final initial = await _fcm.getInitialMessage();
      if (initial != null) _handleTap(initial);
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }

    // Show foreground messages as a SnackBar
    FirebaseMessaging.onMessage.listen((msg) {
      final notification = msg.notification;
      if (notification == null || messengerKey == null) return;
      final title = notification.title ?? '';
      final body  = notification.body  ?? '';
      messengerKey.currentState?.showSnackBar(SnackBar(
        content: Text(title.isNotEmpty ? '$title\n$body' : body,
            style: const TextStyle(fontSize: 13)),
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ));
    });
  }

  static void _handleTap(RemoteMessage msg) {
    final d = msg.data;
    if (d['type'] != 'alert') return;
    final deviceId = d['deviceId'] as String? ?? '';
    if (deviceId.isEmpty) return;
    pendingAlertTap.value = AlertTap(
      deviceId:  deviceId,
      alertId:   d['alertId'] as String? ?? '',
      alertType: d['alertType'] as String? ?? '',
    );
  }

  static Future<void> _saveToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection(AppConstants.colUsers).doc(uid).set({
        'fcmToken':          token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Could not save FCM token: $e');
    }
  }

  /// Call BEFORE signing out: this phone stops getting the user's alerts
  /// (another person may sign in on it next).
  static Future<void> clearTokenForSignOut() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final t = _token;
    if (uid == null || t == null) return;
    try {
      final ref = _db.collection(AppConstants.colUsers).doc(uid);
      final snap = await ref.get();
      if (snap.data()?['fcmToken'] == t) {
        await ref.update({'fcmToken': FieldValue.delete()});
      }
    } catch (e) {
      debugPrint('Could not clear FCM token: $e');
    }
  }

  /// Cloud Function sendTestNotification: pushes "Test notification" to this
  /// user's phone. Returns null when sent, else a message to show.
  static Future<String?> sendTestNotification() async {
    try {
      final t = await _fcm.getToken();
      if (t != null) { _token = t; await _saveToken(t); }
      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('sendTestNotification')
          .call<void>();
      return null;
    } on FirebaseFunctionsException catch (e) {
      // e.message is Firebase's English text; show the code in the app language.
      return l10nNow.notifTestFailedCode(e.code);
    } catch (e) {
      debugPrint('[FCM] test notification failed: $e');
      return l10nNow.notifTestFailed;
    }
  }
}
