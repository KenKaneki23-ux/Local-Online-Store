import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:seller_app/features/orders/data/order_model.dart';
import 'package:seller_app/features/orders/presentation/providers/order_provider.dart';
import 'package:seller_app/core/services/push_notification_service.dart';

class OrderDashboardScreen extends ConsumerStatefulWidget {
  const OrderDashboardScreen({super.key});

  @override
  ConsumerState<OrderDashboardScreen> createState() => _OrderDashboardScreenState();
}

class _OrderDashboardScreenState extends ConsumerState<OrderDashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Initialize Push Notifications when Dashboard loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(pushNotificationServiceProvider).init();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(sellerOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop Orders'),
      ),
      body: ordersAsync.when(
        data: (orders) => orders.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text('No orders received yet', style: TextStyle(color: Colors.grey, fontSize: 18)),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.read(sellerOrdersProvider.notifier).refresh(),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return OrderCard(order: order);
                  },
                ),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }
}

class OrderCard extends ConsumerWidget {
  final Order order;
  const OrderCard({super.key, required this.order});

  Color _getStatusColor(String status) {
    final s = status.toUpperCase();
    if (s.contains('PENDING')) return Colors.orange;
    if (s.contains('ACCEPTED') && s.contains('SELLER')) return Colors.blue;
    if (s.contains('REJECTED')) return Colors.red;
    if (s == 'RIDER_ASSIGNED' || s == 'ASSIGNED_TO_RIDER') return Colors.amber;
    if (s == 'ACCEPTED') return Colors.teal;
    if (s == 'PICKED' || s == 'IN_TRANSIT' || s == 'PICKED_UP') return Colors.indigo;
    if (s == 'DELIVERED') return Colors.green;
    if (s.contains('READY') || s.contains('PREPARED')) return Colors.purple;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = DateFormat('MMM d, h:mm a').format(order.createdAt);
    final status = order.status.toUpperCase();

    return InkWell(
      onTap: () => context.push('/order_details', extra: order),
      child: Card(
        margin: const EdgeInsets.only(bottom: 16),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order #${order.id.length > 8 ? order.id.substring(0, 8).toUpperCase() : order.id.toUpperCase()}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status.replaceAll('_', ' '),
                      style: TextStyle(
                        color: _getStatusColor(status),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(dateStr, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
              const Divider(height: 24),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(order.customerName ?? 'Customer', style: const TextStyle(fontWeight: FontWeight.w500)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.deliveryAddress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...order.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Text('${item.quantity}x ', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(item.productName ?? 'Product'),
                    const Spacer(),
                    Text('\$${item.finalPrice.toStringAsFixed(2)}'),
                  ],
                ),
              )),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    '\$${order.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.indigo),
                  ),
                ],
              ),
              if (order.status == 'PENDING') ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => ref.read(sellerOrdersProvider.notifier).rejectOrder(order.id),
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                        child: const Text('Reject'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => ref.read(sellerOrdersProvider.notifier).acceptOrder(order.id),
                        child: const Text('Accept'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
