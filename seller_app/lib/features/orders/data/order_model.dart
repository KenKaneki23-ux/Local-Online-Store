class OrderItem {
  final String id;
  final String productId;
  final int quantity;
  final double finalPrice;
  final String? productName; // May be joined from product

  OrderItem({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.finalPrice,
    this.productName,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: (json['orderItemId'] ?? json['id'] ?? '').toString(),
      productId: (json['productId'] ?? json['product_id'] ?? '').toString(),
      quantity: json['quantity'] ?? 0,
      finalPrice: double.tryParse(json['finalPrice']?.toString() ?? '') ?? 
                  double.tryParse(json['unit_price']?.toString() ?? '') ?? 0.0,
      productName: json['productName'] ?? (json['products'] != null ? json['products']['name'] : null) ?? (json['product'] != null ? json['product']['name'] : null),
    );
  }
}

class Order {
  final String id;
  final String status;
  final double totalAmount;
  final String deliveryAddress;
  final DateTime createdAt;
  final List<OrderItem> items;
  final String? customerName;
  final String? customerPhone;

  Order({
    required this.id,
    required this.status,
    required this.totalAmount,
    required this.deliveryAddress,
    required this.createdAt,
    required this.items,
    this.customerName,
    this.customerPhone,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: (json['orderId'] ?? json['id'] ?? '').toString(),
      status: (json['status'] as String? ?? '').toUpperCase(),
      totalAmount: double.tryParse(json['totalAmount']?.toString() ?? '') ?? 
                   double.tryParse(json['total_amount']?.toString() ?? '') ?? 0.0,
      deliveryAddress: json['deliveryAddress'] ?? json['delivery_address'] ?? '',
      createdAt: DateTime.parse(json['createdAt'] ?? json['created_at'] ?? DateTime.now().toIso8601String()),
      items: (json['items'] as List? ?? json['order_items'] as List? ?? []).map((i) => OrderItem.fromJson(i)).toList(),
      customerName: json['customer'] != null ? json['customer']['name'] : (json['customer_profiles'] != null ? json['customer_profiles']['name'] : 'Customer'),
      customerPhone: json['customer'] != null ? json['customer']['phone'] : (json['customer_profiles'] != null ? json['customer_profiles']['phone'] : ''),
    );
  }
}
