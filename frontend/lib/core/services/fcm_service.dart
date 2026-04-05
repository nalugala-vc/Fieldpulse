import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/navigation/fcm_navigation.dart';
import 'package:fieldpulse/core/notifications/controllers/notifications_controller.dart';
import 'package:fieldpulse/core/routes/app_router.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:injectable/injectable.dart';

/// Top-level handler required by FCM for background/terminated messages.
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FCM] Background message: ${message.messageId}');
}

@lazySingleton
class FcmService {
  FcmService(this._http);

  final AuthorizedHttp _http;

  final _messaging = FirebaseMessaging.instance;
  final _localNotifs = FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenRefreshSub;

  static const _jobChannel = AndroidNotificationChannel(
    'job_updates',
    'Job Updates',
    description: 'Notifications for job assignments and status changes',
    importance: Importance.high,
    playSound: true,
  );

  static const _chatChannel = AndroidNotificationChannel(
    'chat_messages',
    'Chat Messages',
    description: 'Notifications for new chat messages',
    importance: Importance.high,
    playSound: true,
  );

  // ── Public API ────────────────────────────────────────────────────────────

  Future<void> init() async {
    await _requestPermission();
    await _setupLocalNotifications();
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
    _listenForeground();
    _listenNotificationTap();
    _tokenRefreshSub ??= _messaging.onTokenRefresh.listen(_pushTokenToBackend);
  }

  Future<void> registerToken() async {
    if (Platform.isIOS) {
      await _waitForApnsToken();
    }
    try {
      final token = await _messaging.getToken();
      if (token == null) return;
      await _pushTokenToBackend(token);
    } catch (e) {
      if (kDebugMode) debugPrint('[FCM] Token registration error: $e');
    }
  }

  Future<void> deregisterToken() async {
    try {
      await _http.delete(
        Uri.parse('${AppConfigs.appBaseUrl}${Endpoints.pushTokenDelete}'),
      );
      await _messaging.deleteToken();
    } catch (_) {}
  }

  // ── Private ───────────────────────────────────────────────────────────────

  Future<void> _waitForApnsToken() async {
    const attempts = 40;
    const delay = Duration(milliseconds: 500);
    for (var i = 0; i < attempts; i++) {
      final apns = await _messaging.getAPNSToken();
      if (apns != null && apns.isNotEmpty) return;
      await Future<void>.delayed(delay);
    }
    if (kDebugMode) {
      debugPrint('[FCM] APNs token not available after ${attempts * 500 ~/ 1000}s.');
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
      if (kDebugMode) debugPrint('[FCM] Backend push-token POST failed: $e');
    }
  }

  Future<void> _requestPermission() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> _setupLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    await _localNotifs.initialize(
      const InitializationSettings(android: androidInit, iOS: darwinInit),
      onDidReceiveNotificationResponse: (response) {
        if (response.payload != null) {
          try {
            final data = jsonDecode(response.payload!) as Map<String, dynamic>;
            _routeFromData(data);
          } catch (_) {}
        }
      },
    );

    final androidPlugin = _localNotifs
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_jobChannel);
    await androidPlugin?.createNotificationChannel(_chatChannel);
  }

  void _listenForeground() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification == null) return;

      final type = message.data['type'] ?? '';
      final channelId =
          type == 'new_message' ? _chatChannel.id : _jobChannel.id;
      final channelName =
          type == 'new_message' ? _chatChannel.name : _jobChannel.name;

      _localNotifs.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );

      // Refresh unread badge count
      try {
        Get.find<NotificationsController>().refreshUnreadCount();
      } catch (_) {}
    });
  }

  void _listenNotificationTap() {
    FirebaseMessaging.instance.getInitialMessage().then(_handleMessageOpen);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpen);
  }

  void _handleMessageOpen(RemoteMessage? message) {
    if (message == null) return;
    _routeFromData(message.data);
  }

  void _routeFromData(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    if (type == 'new_message') {
      final raw = data['conversation_id']?.toString() ?? '';
      final convId = int.tryParse(raw);
      if (convId != null) {
        FcmNavigation.pendingConversationId = convId;
        _scheduleGoToChatsTabForCurrentUser();
      }
      return;
    }
    if (type == 'job_assigned' || type == 'job_edited') {
      final jobId = int.tryParse(data['job_id']?.toString() ?? '');
      if (jobId != null) {
        FcmNavigation.pendingJobId = jobId;
        FcmNavigation.pendingJobRole = 'technician';
      }
      return;
    }
    if (type == 'job_started' || type == 'job_completed') {
      final jobId = int.tryParse(data['job_id']?.toString() ?? '');
      if (jobId != null) {
        FcmNavigation.pendingJobId = jobId;
        FcmNavigation.pendingJobRole = 'manager';
      }
    }
  }

  /// After login / while on nested routes, bring the correct home shell up and
  /// select the Chats tab so [ManagerMainNavigation]/[TechnicianMainNavigation]
  /// can open the thread on the next frame.
  void _scheduleGoToChatsTabForCurrentUser() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = getIt<SessionStore>().currentUser;
      if (user == null) return;
      // Use [GoRouter] on the singleton — avoids a root [GlobalKey] that
      // reparents badly on hot reload / navigator rebuilds.
      final router = getIt<AppRouter>().goRouter;
      if (user.isManager) {
        router.go(AppRoutePaths.managerHome, extra: {'initialTab': 2});
      } else if (user.isTechnician) {
        router.go(AppRoutePaths.technicianHome, extra: {'initialTab': 1});
      }
    });
  }
}
