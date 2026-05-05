import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/features/orders/data/order_model.dart';
import 'package:seller_app/features/orders/data/order_repository.dart';

final sellerOrdersProvider = AsyncNotifierProvider<SellerOrderNotifier, List<Order>>(SellerOrderNotifier.new);

class SellerOrderNotifier extends AsyncNotifier<List<Order>> {
  Timer? _timer;

  @override
  Future<List<Order>> build() async {
    _startPolling();
    ref.onDispose(() => _timer?.cancel());
    return await ref.read(orderRepositoryProvider).getSellerOrders();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      return await ref.read(orderRepositoryProvider).getSellerOrders();
    });
  }

  Future<void> acceptOrder(String orderId) async {
    await ref.read(orderRepositoryProvider).processOrder(orderId, 'ACCEPT');
    await refresh();
  }

  Future<void> rejectOrder(String orderId) async {
    await ref.read(orderRepositoryProvider).processOrder(orderId, 'REJECT');
    await refresh();
  }

  Future<void> markPrepared(String orderId) async {
    await ref.read(orderRepositoryProvider).markAsPrepared(orderId);
    await refresh();
  }
}
