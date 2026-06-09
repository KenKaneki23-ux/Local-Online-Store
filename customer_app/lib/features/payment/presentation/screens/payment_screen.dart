import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../checkout/data/checkout_repository.dart';
import '../../../../core/utils/currency.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  final double amount;
  final String deliveryAddress;
  final String? deliveryCoordinates; // "lat,lng" from customer GPS, optional

  const PaymentScreen({
    super.key,
    required this.amount,
    required this.deliveryAddress,
    this.deliveryCoordinates,
  });

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _isProcessing = false;

  void _confirmOrder() async {
    setState(() {
      _isProcessing = true;
    });
    
    try {
      final cartItems = ref.read(cartProvider);
      final checkoutRepo = ref.read(checkoutRepositoryProvider);
      
      // Map cart items to the format expected by the backend
      final orderItems = cartItems.map((item) => {
        'productId': item.product.id,
        'quantity': item.quantity,
        'finalPrice': item.product.price,
        'sellerId': item.product.shopId,
      }).toList();

      // Place the order — include GPS coordinates if captured
      final orderId = await checkoutRepo.placeOrder(
        items: orderItems,
        totalAmount: widget.amount,
        deliveryAddress: widget.deliveryAddress,
        deliveryCoordinates: widget.deliveryCoordinates,
      );

      if (mounted) {
        ref.read(cartProvider.notifier).clear();
        context.go('/cart/checkout/success', extra: orderId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm Order')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.receipt_long, size: 80, color: Colors.blueAccent),
            const SizedBox(height: 24),
            Text(
              'Order Total: ${formatCurrency(widget.amount)}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              widget.deliveryAddress,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            // Show GPS confirmation badge if coordinates were captured
            if (widget.deliveryCoordinates != null) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.gps_fixed, size: 14, color: Colors.green),
                  const SizedBox(width: 4),
                  Text(
                    'GPS location captured',
                    style: TextStyle(fontSize: 12, color: Colors.green.shade700),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Review your order details before sending it to the store.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _confirmOrder,
              icon: _isProcessing 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                  : const Icon(Icons.check_circle_outline),
              label: Text(_isProcessing ? 'Placing order...' : 'Confirm Order'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 18),
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
