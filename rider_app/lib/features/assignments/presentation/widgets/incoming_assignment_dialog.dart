import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';
import 'package:rider_app/features/assignments/presentation/providers/incoming_assignment_provider.dart';
import 'package:rider_app/core/api_client.dart';

class IncomingAssignmentDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> assignmentData;

  const IncomingAssignmentDialog({super.key, required this.assignmentData});

  @override
  ConsumerState<IncomingAssignmentDialog> createState() => _IncomingAssignmentDialogState();
}

class _IncomingAssignmentDialogState extends ConsumerState<IncomingAssignmentDialog> {
  Timer? _timer;
  int _timeLeft = 20;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0) {
        setState(() {
          _timeLeft--;
        });
      } else {
        _timer?.cancel();
        if (mounted && !_isProcessing) {
          _handleAction('REJECTED');
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _handleAction(String status) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    _timer?.cancel();

    try {
      final orderId = widget.assignmentData['orderId'];
      final apiClient = ref.read(apiClientProvider);
      
      final response = await apiClient.put(
        '/orders/$orderId/accept-rider', 
        {'status': status}
      );

      if (response.statusCode >= 300) {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }

      ref.read(incomingAssignmentProvider.notifier).clearAssignment();
      ref.invalidate(activeAssignmentsProvider);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delivery_dining, size: 64, color: Colors.green),
            const SizedBox(height: 16),
            const Text(
              'New Delivery Request!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Pickup: ${widget.assignmentData['pickupAddress'] ?? 'Store'}'),
            Text('Dropoff: ${widget.assignmentData['dropoffAddress'] ?? 'Customer'}'),
            const SizedBox(height: 24),
            Text(
              '$_timeLeft s',
              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 24),
            _isProcessing
                ? const CircularProgressIndicator()
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                        onPressed: () => _handleAction('REJECTED'),
                        child: const Text('Reject'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                        onPressed: () => _handleAction('ACCEPTED'),
                        child: const Text('Accept'),
                      ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}
