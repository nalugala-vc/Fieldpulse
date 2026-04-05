import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/notifications/models/notification_model.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class NotificationsRepository {
  NotificationsRepository(this._http);

  final AuthorizedHttp _http;

  Uri _url(String path) => Uri.parse('${AppConfigs.appBaseUrl}$path');

  Future<List<AppNotification>> listNotifications({bool unreadOnly = false}) async {
    final uri = _url(Endpoints.notifications)
        .replace(queryParameters: unreadOnly ? {'unread_only': 'true'} : null);
    final res = await _http.get(uri);
    if (res.statusCode != 200) return [];
    final list = jsonDecode(res.body) as List<dynamic>;
    return list
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> getUnreadCount() async {
    try {
      final res = await _http.get(_url(Endpoints.notificationsUnreadCount));
      if (res.statusCode != 200) return 0;
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return (json['count'] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> markRead(int id) async {
    await _http.post(_url(Endpoints.notificationRead(id)));
  }

  Future<void> markAllRead() async {
    await _http.post(_url(Endpoints.notificationsReadAll));
  }
}
