import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:injectable/injectable.dart';

/// Top-level handler required by FCM for background/terminated messages.
/// Must be a top-level (non-anonymous) function.
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized when this is called.
  debugPrint('[FCM] Background message: ${message.messageId}');
}

/// Manages Firebase Cloud Messaging: initialization, token registration,
/// and foreground/background notification routing.
@lazySingleton
class FcmService {
  FcmService(this._http);

  final AuthorizedHttp _http;

  final _messaging = FirebaseMessaging.instance;
  final _localNotifs = FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenRefreshSub;

  /// Android high-importance notification channel for chat messages.
  static const _chatChannel = AndroidNotificationChannel(
    'chat_messages',
    'Chat Messages',
    description: 'Notifications for new chat messages',
    importance: Importance.high,
    playSound: true,
  );

  // ── Public API ────────────────────────────────────────────────────────────

  /// Call once at app start (after [Firebase.initializeApp]).
  Future<void> init() async {
    await _requestPermission();
    await _setupLocalNotifications();
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
    _listenForeground();
    _listenNotificationTap();

    // One subscription for the app lifetime (avoid stacking listeners on each login).
    _tokenRefreshSub ??= _messaging.onTokenRefresh.listen(_pushTokenToBackend);
  }

  /// Obtain the FCM token and register it with the FieldPulse backend.
  Future<void> registerToken() async {
    // iOS: FCM wraps APNs — [apns-token-not-set] means we called getToken()
    // before Apple handed Firebase an APNs device token (async, can be seconds).
    // Simulator often never gets a real APNs token; use a physical device for push.
    if (Platform.isIOS) {
      await _waitForApnsToken();
    }
    try {
      final token = await _messaging.getToken();
      if (token == null) return;
      await _pushTokenToBackend(token);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Token registration error: $e');
      }
    }
  }

  /// Poll until APNs token exists or timeout (iOS only).
  Future<void> _waitForApnsToken() async {
    const attempts = 40;
    const delay = Duration(milliseconds: 500);
    for (var i = 0; i < attempts; i++) {
      final apns = await _messaging.getAPNSToken();
      if (apns != null && apns.isNotEmpty) return;
      await Future<void>.delayed(delay);
    }
    if (kDebugMode) {
      debugPrint(
        '[FCM] APNs token not available after ${attempts * delay.inMilliseconds ~/ 1000}s. '
        'Common causes: iOS Simulator (no real push), missing Push capability, '
        'or user denied notification permission.',
      );
    }
  }

  Future<void> _pushTokenToBackend(String token) async {
    try {
      final platform = Platform.isIOS ? 'ios' : 'android';
      await _http.post(
        Uri.parse('${AppConfigs.appBaseUrl}${Endpoints.pushToken}'),
        body: jsonEncode({'token': token, 'platform': platform}),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Backend push-token POST failed: $e');
      }
    }
  }

  /// Deregister the push token (call on logout).
  Future<void> deregisterToken() async {
    try {
      await _http.delete(
        Uri.parse('${AppConfigs.appBaseUrl}${Endpoints.pushTokenDelete}'),
      );
      await _messaging.deleteToken();
    } catch (_) {}
  }

  // ── Private ───────────────────────────────────────────────────────────────

  Future<void> _requestPermission() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    // iOS: show foreground notifications via APNs as well
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> _setupLocalNotifications() async {
    const androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    await _localNotifs.initialize(
      const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      ),
    );

    // Create Android notification channel
    final androidPlugin = _localNotifs
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_chatChannel);
  }

  void _listenForeground() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification == null) return;

      // On Android, FCM doesn't show heads-up when app is in foreground —
      // show via local notifications instead.
      _localNotifs.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _chatChannel.id,
            _chatChannel.name,
            channelDescription: _chatChannel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );
    });
  }

  void _listenNotificationTap() {
    // App opened from a terminated state via notification
    FirebaseMessaging.instance.getInitialMessage().then(_handleMessageOpen);

    // App opened from background via notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpen);
  }

  void _handleMessageOpen(RemoteMessage? message) {
    if (message == null) return;
    final data = message.data;
    final type = data['type'];
    if (type == 'new_message') {
      // Navigation is handled by the router — store the target and navigate
      // once the widget tree is ready.
      final convId = int.tryParse(data['conversation_id'] ?? '');
      if (convId != null) {
        FcmNavigation.pendingConversationId = convId;
      }
    }
  }
}

/// Holds pending deep-link navigation targets set by FCM taps.
/// The root navigator reads this on startup / resume.
class FcmNavigation {
  FcmNavigation._();
  static int? pendingConversationId;
}
