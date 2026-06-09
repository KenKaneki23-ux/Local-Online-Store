import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:seller_app/features/orders/data/order_model.dart';
import 'package:seller_app/features/orders/presentation/providers/order_provider.dart';

// Statuses that require the preparation timer
const _timerStatuses = {
  'SELLER_ACCEPTED',
  'ACCEPTED_BY_SELLER',
  'RIDER_ASSIGNED',
  'ASSIGNED_TO_RIDER',
  'ACCEPTED',
};

class OrderDetailsScreen extends ConsumerWidget {
  final Order order;
  const OrderDetailsScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = DateFormat('MMM d, yyyy • h:mm a').format(order.createdAt);
    final statusUpper = order.status.toUpperCase();
    final showTimer = _timerStatuses.contains(statusUpper);

    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${order.id.substring(0, 8).toUpperCase()}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 20, color: Colors.grey),
                const SizedBox(width: 8),
                Text(dateStr, style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Customer Details',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(order.customerName ?? 'Customer'),
              subtitle: Text(order.customerPhone ?? 'No phone provided'),
            ),
            const SizedBox(height: 24),
            const Text('Delivery Address',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text(order.deliveryAddress,
                style: const TextStyle(fontSize: 15, height: 1.4)),
            const Divider(height: 48),
            const Text('Order Items',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 16),
            ...order.items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('${item.quantity}x',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(item.productName ?? 'Product',
                              style: const TextStyle(fontSize: 16))),
                      Text(
                          '\$${(item.finalPrice * item.quantity).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                    ],
                  ),
                )),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Amount',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('\$${order.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo)),
              ],
            ),
            const SizedBox(height: 48),

            // Action buttons
            if (statusUpper.contains('PENDING'))
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await ref
                            .read(sellerOrdersProvider.notifier)
                            .rejectOrder(order.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('Reject Order'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await ref
                            .read(sellerOrdersProvider.notifier)
                            .acceptOrder(order.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('Accept Order'),
                    ),
                  ),
                ],
              )
            else if (showTimer) ...[
              // Preparation timer — FR-S-07
              _PreparationTimer(orderId: order.id),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    _PreparationTimer.clearTimer(order.id);
                    await ref
                        .read(sellerOrdersProvider.notifier)
                        .markPrepared(order.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Mark as Prepared',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                ),
              ),
            ] else
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Order Status: ${order.status.toUpperCase().replaceAll('_', ' ')}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.indigo),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 10-minute countdown timer widget (FR-S-07).
/// Uses a static map to persist start times across navigations within the
/// same app session.
class _PreparationTimer extends StatefulWidget {
  final String orderId;

  const _PreparationTimer({required this.orderId});

  // Persists start times across widget rebuilds / navigations
  static final Map<String, DateTime> _startTimes = {};

  static void clearTimer(String orderId) {
    _startTimes.remove(orderId);
  }

  @override
  State<_PreparationTimer> createState() => _PreparationTimerState();
}

class _PreparationTimerState extends State<_PreparationTimer> {
  static const int _totalSeconds = 600; // 10 minutes
  Timer? _ticker;
  int _remaining = _totalSeconds;

  @override
  void initState() {
    super.initState();
    // Record start time only on first mount for this order
    _PreparationTimer._startTimes.putIfAbsent(
        widget.orderId, () => DateTime.now());
    _updateRemaining();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _updateRemaining();
    });
  }

  void _updateRemaining() {
    final start = _PreparationTimer._startTimes[widget.orderId];
    if (start == null) return;
    final elapsed = DateTime.now().difference(start).inSeconds;
    setState(() {
      _remaining = (_totalSeconds - elapsed).clamp(0, _totalSeconds);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Color get _timerColor {
    if (_remaining <= 0) return Colors.red;
    if (_remaining <= 120) return Colors.amber.shade700;
    return Colors.green.shade700;
  }

  String get _formattedTime {
    final minutes = _remaining ~/ 60;
    final seconds = _remaining % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _timerColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _timerColor.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_outlined, color: _timerColor, size: 22),
              const SizedBox(width: 8),
              Text(
                'Preparation Time Remaining',
                style: TextStyle(
                  color: _timerColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _formattedTime,
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: _timerColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (_remaining == 0) ...[
            const SizedBox(height: 8),
            Text(
              'Time is up! Please mark the order as prepared.',
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
