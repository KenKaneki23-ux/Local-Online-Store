import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/notifications_provider.dart';
import '../../../../../core/widgets/app_async_widgets.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconForType(String type) {
    switch (type) {
      case 'ACCEPTED_BY_SELLER':
        return Icons.check_circle_outline;
      case 'REJECTED_BY_SELLER':
        return Icons.cancel_outlined;
      case 'PREPARED_BY_SELLER':
        return Icons.restaurant_outlined;
      case 'ASSIGNED_TO_RIDER':
        return Icons.delivery_dining;
      case 'PICKED_UP':
        return Icons.directions_bike;
      case 'IN_TRANSIT':
        return Icons.local_shipping_outlined;
      case 'DELIVERED':
        return Icons.check_circle;
      case 'NO_RIDER_AVAILABLE':
        return Icons.person_off_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _colorForType(BuildContext context, String type) {
    final scheme = Theme.of(context).colorScheme;
    switch (type) {
      case 'ACCEPTED_BY_SELLER':
      case 'PREPARED_BY_SELLER':
      case 'ASSIGNED_TO_RIDER':
      case 'PICKED_UP':
      case 'IN_TRANSIT':
        return scheme.primary;
      case 'DELIVERED':
        return Colors.green;
      case 'REJECTED_BY_SELLER':
      case 'NO_RIDER_AVAILABLE':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM, h:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifAsync = ref.watch(notificationsProvider);
    final unreadCount = ref.watch(unreadCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unreadCount > 0)
            TextButton.icon(
              icon: const Icon(Icons.done_all),
              label: const Text('Mark all read'),
              onPressed: () => ref.read(notificationsProvider.notifier).markAllAsRead(),
            ),
        ],
      ),
      body: notifAsync.when(
        loading: () => const AppLoadingIndicator(label: 'Loading notifications...'),
        error: (err, _) => AppErrorWidget(
          message: 'Could not load notifications.',
          onRetry: () => ref.read(notificationsProvider.notifier).refresh(),
        ),
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 72, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    'No notifications yet',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Order updates will appear here.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade500),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.read(notificationsProvider.notifier).refresh(),
            child: ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final n = notifications[index];
                final iconColor = _colorForType(context, n.type);

                return InkWell(
                  onTap: () {
                    if (!n.isRead) {
                      ref.read(notificationsProvider.notifier).markAsRead(n.id);
                    }
                  },
                  child: Container(
                    color: n.isRead ? null : Theme.of(context).colorScheme.primaryContainer.withAlpha(50),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: iconColor.withAlpha(30),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(_iconForType(n.type), color: iconColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.message,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDate(n.createdAt),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        if (!n.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 4, left: 8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
