import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/features/assignments/models/assignment_model.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';

final incomingAssignmentProvider =
    NotifierProvider<IncomingAssignmentNotifier, Map<String, dynamic>?>(
        IncomingAssignmentNotifier.new);

class IncomingAssignmentNotifier extends Notifier<Map<String, dynamic>?> {
  Timer? _timer;

  @override
  Map<String, dynamic>? build() {
    _startPolling();
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void _startPolling() {
    _timer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final repo = ref.read(assignmentRepositoryProvider);
        final assignments = await repo.getAssignments();

        // Look for assignments with status 'assigned' (pending rider acceptance)
        final pending = assignments.where((AssignmentModel a) {
          return a.status.toUpperCase() == 'ASSIGNED';
        }).toList();

        if (pending.isNotEmpty) {
          final first = pending.first;
          final asMap = _toMap(first);
          if (state == null || state!['assignmentId'] != first.assignmentId) {
            state = asMap;
          }
        } else {
          if (state != null) state = null;
        }
      } catch (_) {
        // Polling errors are silent
      }
    });
  }

  /// Convert an [AssignmentModel] to the legacy Map format expected by
  /// [IncomingAssignmentDialog].
  Map<String, dynamic> _toMap(AssignmentModel a) {
    return {
      'assignmentId': a.assignmentId,
      'orderId': a.orderId,          // used by dialog to call PUT /orders/:id/accept-rider
      'status': a.status,
      'deliveryAddress': a.deliveryAddress,
      'pickupAddress': a.shopName,   // dialog shows this as pickup
      'dropoffAddress': a.deliveryAddress, // dialog shows this as dropoff
      'shopName': a.shopName,
      'totalAmount': a.totalAmount,
      'items': a.items
          .map((i) => {
                'productId': i.productId,
                'quantity': i.quantity,
                'unitPrice': i.unitPrice,
                'productName': i.productName,
              })
          .toList(),
    };
  }

  void setAssignment(Map<String, dynamic> assignment) => state = assignment;
  void clearAssignment() => state = null;
}
