import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api_client.dart';
import 'notification_model.dart';

class NotificationsRepository {
  final ApiClient _client;
  NotificationsRepository(this._client);

  Future<List<AppNotification>> getNotifications() async {
    final response = await _client.get('/api/notifications');
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((e) => AppNotification.fromJson(e)).toList();
    }
    return [];
  }

  Future<void> markAsRead(String notificationId) async {
    await _client.put('/api/notifications/$notificationId/read', {});
  }

  Future<void> markAllAsRead() async {
    await _client.put('/api/notifications/read-all', {});
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return NotificationsRepository(client);
});
