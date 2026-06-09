import 'package:latlong2/latlong.dart';

/// Model for a delivery assignment returned by GET /api/orders (rider role).
///
/// Requirements: 3.1, 3.2, 3.3, 1.3, 1.4
class OrderItemModel {
  final String productId;
  final int quantity;
  final double unitPrice;
  final String productName;

  const OrderItemModel({
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.productName,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final product = json['products'] as Map<String, dynamic>? ?? {};
    return OrderItemModel(
      productId: (json['product_id'] ?? '').toString(),
      quantity: (json['quantity'] as num? ?? 0).toInt(),
      unitPrice: (json['unit_price'] as num? ?? 0).toDouble(),
      productName: (product['name'] ?? '').toString(),
    );
  }
}

class AssignmentModel {
  final String assignmentId;
  final String orderId;
  final String status;
  final String deliveryAddress;
  final String shopName;

  /// "lat,lng" string from shops.coordinates, or null if unavailable.
  final String? shopCoordinates;

  /// "lat,lng" string geocoded from delivery_address, or null if unavailable.
  final String? deliveryCoordinates;

  final List<OrderItemModel> items;
  final double totalAmount;

  const AssignmentModel({
    required this.assignmentId,
    required this.orderId,
    required this.status,
    required this.deliveryAddress,
    required this.shopName,
    this.shopCoordinates,
    this.deliveryCoordinates,
    required this.items,
    required this.totalAmount,
  });

  /// Parses a "lat,lng" string into a [LatLng].
  /// Returns null for null input or malformed strings.
  static LatLng? _parseCoords(String? coords) {
    if (coords == null || coords.isEmpty) return null;
    final parts = coords.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    return LatLng(lat, lng);
  }

  /// Parsed shop (pickup) coordinates, or null if unavailable/malformed.
  LatLng? get shopLatLng => _parseCoords(shopCoordinates);

  /// Parsed delivery (dropoff) coordinates, or null if unavailable/malformed.
  LatLng? get deliveryLatLng => _parseCoords(deliveryCoordinates);

  factory AssignmentModel.fromJson(Map<String, dynamic> json) {
    final order = json['orders'] as Map<String, dynamic>? ?? {};
    final shopData = order['shops'] as Map<String, dynamic>? ?? {};

    final rawItems = order['order_items'] as List<dynamic>? ?? [];
    final items = rawItems
        .map((i) => OrderItemModel.fromJson(i as Map<String, dynamic>))
        .toList();

    // shop_name is returned directly by the Edge Function enrichment
    // shops.name is returned when shops are nested (Node.js backend)
    final shopName = (shopData['name'] ?? order['shop_name'] ?? '').toString();

    return AssignmentModel(
      assignmentId: (json['id'] ?? '').toString(),
      orderId: (order['id'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      deliveryAddress: (order['delivery_address'] ?? '').toString(),
      shopName: shopName,
      shopCoordinates: order['shopCoordinates'] as String?,
      deliveryCoordinates: order['deliveryCoordinates'] as String?,
      items: items,
      totalAmount: (order['total_amount'] as num? ?? 0).toDouble(),
    );
  }
}
