import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../feature/orders/pages/order_detail_screen.dart';

/// Runs when a push arrives while the app is in the background or closed.
/// The system tray shows the notification by itself, so nothing else is
/// needed here. Must be a top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  /// Customers subscribed to this topic receive offers sent from the
  /// Firebase console (Messaging > New campaign > Topic).
  static const String promoTopic = 'promotions';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  GlobalKey<NavigatorState>? _navigatorKey;
  bool _started = false;
  String? _token;

  /// Data of a notification that opened the app from a closed state. The home
  /// screen opens it once it is on screen (see openPendingIfAny).
  Map<String, dynamic>? _pending;

  // ============================================================
  // START
  // ============================================================

  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    if (_started) return;
    _started = true;
    _navigatorKey = navigatorKey;

    // App is open: show a banner.
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);

    // App was in the background and the customer tapped the notification.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _open(message.data);
    });

    // App was closed and the customer tapped the notification.
    try {
      final RemoteMessage? initial = await _messaging.getInitialMessage();
      if (initial != null) _pending = initial.data;
    } catch (e) {
      debugPrint('Initial message check failed: $e');
    }

    // Keep this device's token up to date.
    _messaging.onTokenRefresh.listen(_onTokenRefresh);

    // Register after the first frame so the permission dialog never appears
    // before the app is on screen. Runs again whenever someone logs in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) _registerDevice(user);
      });
    });
  }

  // ============================================================
  // OPENING SCREENS FROM A NOTIFICATION
  // ============================================================

  /// Called by the home screen once it is visible.
  void openPendingIfAny() {
    final Map<String, dynamic>? data = _pending;
    if (data == null) return;

    _pending = null;
    _open(data);
  }

  void _open(Map<String, dynamic> data) {
    final String orderId = data['orderId']?.toString() ?? '';
    final String uid = data['uid']?.toString() ?? '';
    final User? user = FirebaseAuth.instance.currentUser;

    if (orderId.isEmpty || user == null) return;

    // A notification meant for another account is never opened.
    if (uid.isNotEmpty && uid != user.uid) return;

    final NavigatorState? navigator = _navigatorKey?.currentState;
    if (navigator == null) return;

    navigator.push(
      MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId)),
    );
  }

  void _onForegroundMessage(RemoteMessage message) {
    final BuildContext? context = _navigatorKey?.currentContext;
    final RemoteNotification? notification = message.notification;

    if (context == null || notification == null) return;

    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF248A52),
        duration: const Duration(seconds: 6),
        margin: const EdgeInsets.all(15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              notification.title ?? 'Handa Grocery',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            if ((notification.body ?? '').isNotEmpty)
              Text(
                notification.body!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
              ),
          ],
        ),
        action: SnackBarAction(
          label: 'VIEW',
          textColor: Colors.white,
          onPressed: () => _open(message.data),
        ),
      ),
    );
  }

  // ============================================================
  // DEVICE REGISTRATION
  // ============================================================

  CollectionReference<Map<String, dynamic>> _tokens(String uid) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('fcmTokens');
  }

  Future<void> _registerDevice(User user) async {
    try {
      // Android 13+ shows the permission dialog here (only until decided).
      final NotificationSettings settings = await _messaging.requestPermission();

      final bool allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      if (!allowed) {
        debugPrint('Notification permission was not granted.');
        return;
      }

      final String? token = await _messaging.getToken();
      if (token == null) return;

      _token = token;
      await _saveToken(user.uid, token);
      await _syncPromoTopic();
    } catch (e) {
      debugPrint('Device registration failed: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) {
    return _tokens(uid).doc(token).set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _onTokenRefresh(String newToken) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final String? oldToken = _token;
    _token = newToken;

    try {
      await _saveToken(user.uid, newToken);

      if (oldToken != null && oldToken != newToken) {
        await _tokens(user.uid).doc(oldToken).delete();
      }
    } catch (e) {
      debugPrint('Token refresh failed: $e');
    }
  }

  /// Call BEFORE signing out, while the customer is still logged in.
  /// Removes this phone from the account so the next person to use it does
  /// not receive these notifications.
  Future<void> unregisterDevice() async {
    final User? user = FirebaseAuth.instance.currentUser;

    try {
      final String? token = _token ?? await _messaging.getToken();

      if (user != null && token != null) {
        await _tokens(user.uid).doc(token).delete();
      }

      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('Device unregister failed: $e');
    }

    _token = null;
  }

  // ============================================================
  // SETTINGS
  // ============================================================

  Future<bool> notificationsAllowed() async {
    final NotificationSettings settings =
    await _messaging.getNotificationSettings();

    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Offers and promotions are ON unless the customer switched them off.
  Future<bool> isPromoEnabled() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    return doc.data()?['promoNotifications'] != false;
  }

  Future<void> setPromoEnabled(bool enabled) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (enabled) {
      await _messaging.subscribeToTopic(promoTopic);
    } else {
      await _messaging.unsubscribeFromTopic(promoTopic);
    }

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'promoNotifications': enabled,
    }, SetOptions(merge: true));
  }

  Future<void> _syncPromoTopic() async {
    if (await isPromoEnabled()) {
      await _messaging.subscribeToTopic(promoTopic);
    } else {
      await _messaging.unsubscribeFromTopic(promoTopic);
    }
  }

  // ============================================================
  // NOTIFICATION HISTORY (written by the Apps Script, read here)
  // ============================================================

  CollectionReference<Map<String, dynamic>>? _history() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('notifications');
  }

  /// Newest first. null when nobody is logged in.
  Stream<QuerySnapshot<Map<String, dynamic>>>? notificationsStream() {
    return _history()
        ?.orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
  }

  /// Number of unread notifications (counts up to 10).
  Stream<int> unreadCount() {
    final CollectionReference<Map<String, dynamic>>? col = _history();
    if (col == null) return Stream.value(0);

    return col
        .where('read', isEqualTo: false)
        .limit(10)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Future<void> markRead(String id) async {
    try {
      await _history()?.doc(id).update({'read': true});
    } catch (e) {
      debugPrint('Mark read failed: $e');
    }
  }

  Future<void> markAllRead() async {
    final CollectionReference<Map<String, dynamic>>? col = _history();
    if (col == null) return;

    final unread = await col.where('read', isEqualTo: false).limit(100).get();
    if (unread.docs.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  Future<void> delete(String id) async {
    try {
      await _history()?.doc(id).delete();
    } catch (e) {
      debugPrint('Delete notification failed: $e');
    }
  }
}