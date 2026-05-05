import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:seller_app/core/api_client.dart';
import 'package:seller_app/core/routing/app_router.dart';

// Top-level function to handle background messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Handling a background message: ${message.messageId}');
}

class PushNotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final ApiClient _apiClient;

  PushNotificationService(this._apiClient);

  Future<void> init() async {
    try {
      final NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        final String? token = await _fcm.getToken();
        if (token != null) await _sendTokenToBackend(token);

        _fcm.onTokenRefresh.listen(_sendTokenToBackend);

        // Foreground messages — show in-app banner (FR-S-05)
        FirebaseMessaging.onMessage.listen(_showForegroundBanner);

        // Background messages
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      }
    } catch (e) {
      debugPrint('Failed to initialize push notifications: $e');
    }
  }

  void _showForegroundBanner(RemoteMessage message) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    final title = message.notification?.title ?? 'New Order';
    final body = message.notification?.body ?? '';

    final banner = MaterialBanner(
      leading: const Icon(Icons.notifications, color: Colors.indigo),
      backgroundColor: Colors.indigo.shade50,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          if (body.isNotEmpty)
            Text(body, style: const TextStyle(fontSize: 13)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
            GoRouter.of(context).go('/home');
          },
          child: const Text('View Orders'),
        ),
        TextButton(
          onPressed: () =>
              ScaffoldMessenger.of(context).hideCurrentMaterialBanner(),
          child: const Text('Dismiss'),
        ),
      ],
    );

    ScaffoldMessenger.of(context).showMaterialBanner(banner);

    // Auto-dismiss after 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null) {
        ScaffoldMessenger.of(ctx).hideCurrentMaterialBanner();
      }
    });
  }

  Future<void> _sendTokenToBackend(String token) async {
    try {
      if (await _apiClient.isAuthenticated) {
        await _apiClient.post('/auth/fcm-token', {'token': token});
        debugPrint('FCM token sent to backend');
      }
    } catch (e) {
      debugPrint('Failed to send FCM token to backend: $e');
    }
  }
}

final pushNotificationServiceProvider = Provider((ref) {
  return PushNotificationService(ref.read(apiClientProvider));
});
