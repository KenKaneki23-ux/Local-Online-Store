import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api_client.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/order_status.dart';
import '../../../../core/widgets/app_async_widgets.dart';
import 'package:intl/intl.dart';

class OrderHistoryScreen extends ConsumerStatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  ConsumerState<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends ConsumerState<OrderHistoryScreen> {
  bool _isLoading = true;
  List<dynamic> _orders = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.get('/api/orders');
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        data.sort((a, b) {
          final dateA = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime(0);
          final dateB = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime(0);
          return dateB.compareTo(dateA);
        });
        if (mounted) setState(() { _orders = data; _isLoading = false; });
      } else {
        if (mounted) setState(() { _errorMessage = 'Failed to load orders.'; _isLoading = false; });
      }
    } catch (e) {
      if (mounted) setState(() { _errorMessage = 'Network error. Check your connection.'; _isLoading = false; });
    }
  }

  String _formatDate(String dateString) {
    try {
      return DateFormat('d MMM y, h:mm a').format(DateTime.parse(dateString).toLocal());
    } catch (_) {
      return 'Unknown date';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order History'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchOrders),
        ],
      ),
      body: _isLoading
          ? const AppLoadingIndicator(label: 'Loading orders...')
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _fetchOrders)
              : _orders.isEmpty
                  ? const AppEmptyWidget(
                      icon: Icons.receipt_long_outlined,
                      title: 'No orders yet',
                      subtitle: 'Your placed orders will appear here.',
                    )
                  : ListView.builder(
                      itemCount: _orders.length,
                      itemBuilder: (context, index) {
                        final order = _orders[index];
                        final orderId = order['orderId'] as String? ?? '';
                        final shortId = orderId.length > 8 ? orderId.substring(0, 8) : orderId;
                        final status = (order['status'] as String? ?? '').toUpperCase();
                        final totalAmount = (order['totalAmount'] as num?)?.toDouble() ?? 0.0;
                        final createdAt = order['createdAt'] as String? ?? '';
                        final items = order['items'] as List<dynamic>? ?? [];
                        final terminal = isTerminalOrderStatus(status);
                        final isError = terminal && status != 'DELIVERED';

                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Order #$shortId',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(fontWeight: FontWeight.bold)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isError
                                            ? Theme.of(context).colorScheme.errorContainer
                                            : Theme.of(context).colorScheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        orderStatusLabel(status),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isError
                                              ? Theme.of(context).colorScheme.onErrorContainer
                                              : Theme.of(context).colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text('Placed: ${_formatDate(createdAt)}',
                                    style: Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 8),
                                Text('${items.length} items • ${formatCurrency(totalAmount)}'),
                                const SizedBox(height: 16),
                                if (!terminal)
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      icon: const Icon(Icons.location_on),
                                      label: const Text('Track Order'),
                                      onPressed: () =>
                                          context.push('/orders/tracking', extra: orderId),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
