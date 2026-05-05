import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/notification_model.dart';
import '../../data/notifications_repository.dart';

class NotificationsNotifier extends AsyncNotifier<List<AppNotification>> {
  Timer? _pollingTimer;

  @override
  Future<List<AppNotification>> build() async {
    ref.onDispose(() => _pollingTimer?.cancel());
    _startPolling();
    return _fetchNotifications();
  }

  Future<List<AppNotification>> _fetchNotifications() async {
    final repo = ref.read(notificationsRepositoryProvider);
    return repo.getNotifications();
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      state = await AsyncValue.guard(_fetchNotifications);
    });
  }

  Future<void> markAsRead(String notificationId) async {
    final repo = ref.read(notificationsRepositoryProvider);
    await repo.markAsRead(notificationId);
    // Optimistically update local state
    final current = state.value ?? [];
    state = AsyncData(
      current.map((n) {
        if (n.id == notificationId) {
          return AppNotification(
            id: n.id,
            type: n.type,
            message: n.message,
            isRead: true,
            createdAt: n.createdAt,
          );
        }
        return n;
      }).toList(),
    );
  }

  Future<void> markAllAsRead() async {
    final repo = ref.read(notificationsRepositoryProvider);
    await repo.markAllAsRead();
    final current = state.value ?? [];
    state = AsyncData(
      current.map((n) => AppNotification(
        id: n.id,
        type: n.type,
        message: n.message,
        isRead: true,
        createdAt: n.createdAt,
      )).toList(),
    );
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetchNotifications);
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<AppNotification>>(
        NotificationsNotifier.new);

/// Derived provider: just the unread count, for the badge
final unreadCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(notificationsProvider);
  return notifications.value?.where((n) => !n.isRead).length ?? 0;
});
