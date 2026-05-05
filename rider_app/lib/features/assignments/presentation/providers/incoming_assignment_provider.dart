import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';

final incomingAssignmentProvider = NotifierProvider<IncomingAssignmentNotifier, Map<String, dynamic>?>(IncomingAssignmentNotifier.new);

class IncomingAssignmentNotifier extends Notifier<Map<String, dynamic>?> {
  Timer? _timer;

  @override
  Map<String, dynamic>? build() {
    _startPolling();
    ref.onDispose(() {
      _timer?.cancel();
    });
    return null;
  }

  void _startPolling() {
    _timer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final repo = ref.read(assignmentRepositoryProvider);
        final assignments = await repo.getAssignments();
        
        final pendingAssignments = assignments.where((a) {
          final orderStatus = (a['status'] as String? ?? '').toUpperCase();
          final assignmentStatus = _assignmentStatus(a).toUpperCase();
          return orderStatus == 'RIDER_ASSIGNED' && assignmentStatus == 'ASSIGNED';
        }).toList();

        if (pendingAssignments.isNotEmpty) {
          final pending = pendingAssignments.first as Map<String, dynamic>;
          if (state == null || state!['assignmentId'] != pending['assignmentId']) {
            state = pending;
          }
        } else {
          if (state != null) {
            state = null;
          }
        }
      } catch (e) {
        // Handle error silently during polling
      }
    });
  }

  void setAssignment(Map<String, dynamic> assignment) {
    state = assignment;
  }

  void clearAssignment() {
    state = null;
  }

  String _assignmentStatus(dynamic assignment) {
    if (assignment is! Map<String, dynamic>) return '';
    final assignments = assignment['delivery_assignments'];
    if (assignments is List && assignments.isNotEmpty) {
      final current = assignments.first;
      if (current is Map<String, dynamic>) {
        return (current['status'] as String? ?? '');
      }
    }
    return (assignment['assignmentStatus'] as String? ?? '');
  }
}
