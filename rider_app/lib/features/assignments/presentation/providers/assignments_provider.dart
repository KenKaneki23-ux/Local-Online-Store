import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/core/api_client.dart';
import 'package:rider_app/features/assignments/data/assignment_repository.dart';
import 'package:rider_app/features/assignments/models/assignment_model.dart';

final assignmentRepositoryProvider = Provider((ref) {
  return AssignmentRepository(ref.read(apiClientProvider));
});

/// Fetches all assignments and filters to active ones
/// (ASSIGNED, ACCEPTED, PICKED, IN_TRANSIT).
/// ASSIGNED = waiting for rider to accept (shown so rider can act on them)
/// ACCEPTED/PICKED/IN_TRANSIT = actively in progress
final activeAssignmentsProvider = FutureProvider<List<AssignmentModel>>((ref) async {
  final repo = ref.read(assignmentRepositoryProvider);
  final all = await repo.getAssignments();
  return all.where((a) {
    final s = a.status.toUpperCase();
    return s == 'ASSIGNED' || s == 'ACCEPTED' || s == 'PICKED' || s == 'IN_TRANSIT';
  }).toList();
});
