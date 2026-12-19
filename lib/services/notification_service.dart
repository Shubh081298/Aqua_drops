import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../app_constants.dart';

/// Handles FCM token registration and foreground message display.
class NotificationService {
  NotificationService._();

  static final _fcm = FirebaseMessaging.instance;
  static final _db  = FirebaseFirestore.instance;

  /// Call once from main() after Firebase.initializeApp().
  static Future<void> init({GlobalKey<ScaffoldMessengerState>? messengerKey}) async {
    // Notifications are optional: a blocked permission or a token error must
    // never stop the app from starting (main() awaits this before runApp).
    try {
      // Request permission (iOS / web — no-op on Android 12 and below)
      await _fcm.requestPermission(alert: true, badge: true, sound: true);

      // Store token for the current user (if signed in)
      _fcm.onTokenRefresh.listen(_saveToken);
      final token = await _fcm.getToken();
      if (token != null) await _saveToken(token);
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

  static Future<void> _saveToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db.collection(AppConstants.colUsers).doc(uid).set({
      'fcmToken':          token,
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
