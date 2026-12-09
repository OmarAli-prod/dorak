import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../settings.dart';

/// Registers this device for the turn and queue alerts that the
/// `queueAlerts` Cloud Function (functions/index.js) sends while Dorak is
/// closed. The token lives at pushTokens/{auth uid}, tagged with the member
/// ID that appears in machine queues and the member's alert switches.
final class PushService {
  PushService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  String? _memberId;
  String? _token;
  String? _saved;
  StreamSubscription<String>? _refresh;

  /// Saves this device's token for [memberId]; later token refreshes and
  /// alert-switch changes are saved too. Failures only cost the alerts.
  Future<void> register(String memberId) async {
    if (_memberId == memberId) return;
    _memberId = memberId;
    if (_refresh == null) {
      // ponytail: registration tokens over FCM 17's new FID API, because the
      // Admin SDK in functions/ sends by token. Move both together later.
      // ignore: deprecated_member_use
      _refresh = _messaging.onTokenRefresh.listen((token) {
        _token = token;
        _save();
      });
      settings.addListener(_save);
    }
    try {
      // ignore: deprecated_member_use
      _token = await _messaging.getToken();
    } on Object catch (error) {
      debugPrint('Push token unavailable: $error');
    }
    await _save();
  }

  /// Shows the system notification prompt (Android 13+) the first time it
  /// matters: after the member joins a line. Android only asks twice ever.
  Future<void> askPermission() async {
    try {
      await _messaging.requestPermission();
    } on Object catch (error) {
      debugPrint('Notification permission request failed: $error');
    }
  }

  /// True when Android blocks Dorak's notifications, so closed-app alerts
  /// cannot arrive. False when allowed or when the state cannot be read.
  Future<bool> notificationsBlocked() async {
    try {
      final current = await _messaging.getNotificationSettings();
      return current.authorizationStatus == AuthorizationStatus.denied;
    } on Object {
      return false;
    }
  }

  Future<void> _save() async {
    final uid = _auth.currentUser?.uid, token = _token, memberId = _memberId;
    if (uid == null || token == null || memberId == null) return;
    final key =
        '$uid|$token|$memberId|${settings.turnAlerts}|${settings.queueUpdates}';
    if (key == _saved) return; // settings also notify for theme changes
    _saved = key;
    try {
      await _firestore.collection('pushTokens').doc(uid).set({
        'memberId': memberId,
        'token': token,
        'turnAlerts': settings.turnAlerts,
        'queueUpdates': settings.queueUpdates,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on Object catch (error) {
      _saved = null; // retry on the next change
      debugPrint('Could not save push token: $error');
    }
  }
}

/// Set in main(); tests and the web demo run without push.
PushService? push;
