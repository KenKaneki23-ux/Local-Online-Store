import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api_client.dart';
import '../../../../core/utils/order_status.dart';

class OrderTrackingScreen extends ConsumerStatefulWidget {
  final String? orderId;
  const OrderTrackingScreen({super.key, this.orderId});

  @override
  ConsumerState<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen> {
  int _currentStep = 0;
  Timer? _timer;
  String _orderStatus = 'Fetching...';
  bool _isTerminalStatus = false;
  String? _riderName;
  String? _riderPhone;

  @override
  void initState() {
    super.initState();
    if (widget.orderId != null) {
      _fetchOrderStatus();
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _fetchOrderStatus());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchOrderStatus() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.get('/orders/${widget.orderId}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final status = (data['status'] as String? ?? '').toUpperCase();
        final step = stepForStatus(status);
        final isTerminal = isTerminalOrderStatus(status);

        String? rName;
        String? rPhone;
        final assignment = data['assignment'];
        if (assignment != null && assignment['rider'] != null) {
          rName = assignment['rider']['name'];
          rPhone = assignment['rider']['phone'];
        }

        if (mounted) {
          setState(() {
            _orderStatus = status;
            _currentStep = step;
            _isTerminalStatus = isTerminal;
            _riderName = rName;
            _riderPhone = rPhone;
          });
        }

        if (isTerminal) {
          _timer?.cancel();
          _timer = null;
        }
      }
    } catch (e) {
      debugPrint('Error fetching order status: $e');
    }
  }

  // Status helpers are now in core/utils/order_status.dart

  @override
  Widget build(BuildContext context) {
    if (widget.orderId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Track Order')),
        body: const Center(child: Text('No active order found.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Order'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/orders'),
        ),
      ),
      body: Column(
        children: [
          // Mock Map Area
          Container(
            height: 250,
            width: double.infinity,
            color: Colors.grey.shade300,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map, size: 64, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Mock Map View', style: TextStyle(color: Colors.black54)),
                ],
              ),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Text(
                  'Status: ${orderStatusLabel(_orderStatus)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                if (_isTerminalStatus && _orderStatus != 'DELIVERED') ...[
                  const SizedBox(height: 8),
                  Text(
                    _orderStatus == 'REJECTED_BY_SELLER'
                        ? 'The store rejected this order.'
                        : 'No rider is currently available for this order.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                if (_riderName != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    elevation: 0,
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Icon(Icons.two_wheeler, size: 32, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Rider: $_riderName', style: const TextStyle(fontWeight: FontWeight.bold)),
                              if (_riderPhone != null)
                                Text('Phone: $_riderPhone', style: Theme.of(context).textTheme.bodyMedium),
                            ],
                          )
                        ],
                      ),
                    ),
                  )
                ],
              ],
            ),
          ),

          // Tracking Steps
          Expanded(
            child: Stepper(
              currentStep: _currentStep,
              controlsBuilder: (context, details) => const SizedBox.shrink(),
              steps: [
                Step(
                  title: const Text('Order Placed'),
                  content: const Text('Your order has been received.'),
                  isActive: _currentStep >= 0,
                  state: _currentStep > 0 ? StepState.complete : StepState.indexed,
                ),
                Step(
                  title: const Text('Preparing'),
                  content: const Text('The store is preparing your items.'),
                  isActive: _currentStep >= 1,
                  state: _currentStep > 1 ? StepState.complete : StepState.indexed,
                ),
                Step(
                  title: const Text('Out for Delivery'),
                  content: const Text('Rider is on the way to your location.'),
                  isActive: _currentStep >= 2,
                  state: _currentStep > 2 ? StepState.complete : StepState.indexed,
                ),
                Step(
                  title: const Text('Delivered'),
                  content: const Text('Your order has been delivered!'),
                  isActive: _currentStep >= 3,
                  state: _currentStep == 3 ? StepState.complete : StepState.indexed,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
