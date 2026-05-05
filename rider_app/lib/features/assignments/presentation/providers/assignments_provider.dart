import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/core/api_client.dart';
import 'package:rider_app/features/assignments/data/assignment_repository.dart';

final assignmentRepositoryProvider = Provider((ref) {
  return AssignmentRepository(ref.read(apiClientProvider));
});

final activeAssignmentsProvider = FutureProvider<List<dynamic>>((ref) async {
  final repo = ref.read(assignmentRepositoryProvider);
  final allAssignments = await repo.getAssignments();
  
  // Filter for ACTIVE assignments
  return allAssignments.where((a) {
    final s = (a['status'] as String? ?? '').toUpperCase();
    return s == 'ACCEPTED' || s == 'PICKED' || s == 'IN_TRANSIT';
  }).toList();
});
