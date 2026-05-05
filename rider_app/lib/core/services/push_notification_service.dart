import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/core/api_client.dart';

import 'package:rider_app/features/assignments/presentation/providers/incoming_assignment_provider.dart';

// Top-level function to handle background messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("Handling a background message: ${message.messageId}");
}

class PushNotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final ApiClient _apiClient;
  final Ref _ref;

  PushNotificationService(this._apiClient, this._ref);

  Future<void> init() async {
    // Request permission
    NotificationSettings settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Get the token
      String? token = await _fcm.getToken();
      if (token != null) {
        await _sendTokenToBackend(token);
      }

      // Listen to token refresh
      _fcm.onTokenRefresh.listen((newToken) {
        _sendTokenToBackend(newToken);
      });

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        print("Foreground message received: ${message.data}");
        if (message.data['type'] == 'NEW_ORDER_ASSIGNMENT') {
          _ref.read(incomingAssignmentProvider.notifier).setAssignment(message.data);
        }
      });

      // Handle background messages
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    }
  }

  Future<void> _sendTokenToBackend(String token) async {
    try {
      if (await _apiClient.isAuthenticated) {
        // Send the FCM token to the backend so it can send push notifications
        await _apiClient.post('/auth/fcm-token', {'token': token});
      }
    } catch (e) {
      print('Failed to send FCM token to backend: $e');
    }
  }
}

final pushNotificationServiceProvider = Provider((ref) {
  return PushNotificationService(ref.read(apiClientProvider), ref);
});
