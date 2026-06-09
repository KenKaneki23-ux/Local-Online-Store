import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:rider_app/core/api_client.dart';
import 'package:rider_app/features/profile/presentation/providers/rider_profile_provider.dart';
import 'package:rider_app/core/services/push_notification_service.dart';
import 'package:rider_app/features/assignments/presentation/providers/incoming_assignment_provider.dart';
import 'package:rider_app/features/assignments/presentation/widgets/incoming_assignment_dialog.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';
import 'package:rider_app/features/assignments/models/assignment_model.dart';
import 'package:rider_app/features/dashboard/presentation/widgets/live_rider_map.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isLoadingStatus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(pushNotificationServiceProvider).init();
    });
  }

  Future<void> _toggleStatus(bool currentStatus) async {
    setState(() => _isLoadingStatus = true);
    try {
      String? coordinates;
      if (!currentStatus) {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) throw Exception('Location services are disabled.');

        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) {
            throw Exception('Location permissions are denied');
          }
        }
        if (permission == LocationPermission.deniedForever) {
          throw Exception('Location permissions are permanently denied.');
        }

        final position = await Geolocator.getCurrentPosition();
        coordinates = '${position.latitude},${position.longitude}';
      }

      await ref.read(riderStatusProvider.notifier).toggleStatus(
            !currentStatus,
            currentLocation: coordinates,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoadingStatus = false);
    }
  }

  /// Navigate to the map screen, guarding against missing coordinates.
  /// Requirements: 1.7, 1.8
  void _openMap(AssignmentModel assignment) {
    if (assignment.shopCoordinates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shop location is not available for this order'),
        ),
      );
      return;
    }
    // Removed deliveryCoordinates strict check to allow map access for shop location
    context.push('/map', extra: assignment);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Map<String, dynamic>?>(incomingAssignmentProvider,
        (previous, next) {
      if (next != null &&
          (previous == null || previous['orderId'] != next['orderId'])) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) =>
              IncomingAssignmentDialog(assignmentData: next),
        );
      }
    });

    final profileAsync = ref.watch(riderProfileProvider);
    final isOnline = ref.watch(riderStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rider Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_balance_wallet),
            onPressed: () => context.push('/wallet'),
          ),
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(riderProfileProvider),
          child: ListView(
            padding: const EdgeInsets.all(24.0),
            children: [
              _buildProfileHeader(profile, isOnline),
              const SizedBox(height: 24),
              const LiveRiderMap(),
              const SizedBox(height: 24),
              const Text(
                'Active Deliveries',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _buildActiveAssignments(),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) =>
            Center(child: Text('Error loading profile: $err')),
      ),
    );
  }

  Widget _buildProfileHeader(
      Map<String, dynamic> profile, bool isOnline) {
    return Row(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor:
              Theme.of(context).colorScheme.primaryContainer,
          child: Icon(Icons.person,
              size: 30,
              color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, ${profile['name'] ?? 'Rider'}!',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                isOnline ? 'You are ONLINE' : 'You are OFFLINE',
                style: TextStyle(
                  color: isOnline ? Colors.green : Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        _isLoadingStatus
            ? const CircularProgressIndicator()
            : Switch(
                value: isOnline,
                onChanged: (_) => _toggleStatus(isOnline),
                activeThumbColor: Colors.green,
              ),
      ],
    );
  }

  Widget _buildActiveAssignments() {
    final assignmentsAsync = ref.watch(activeAssignmentsProvider);

    return assignmentsAsync.when(
      data: (assignments) {
        if (assignments.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(Icons.map_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No active assignments',
                      style:
                          TextStyle(color: Colors.grey, fontSize: 18)),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: assignments.length,
          itemBuilder: (context, index) =>
              _buildAssignmentCard(assignments[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error: $err')),
    );
  }

  Widget _buildAssignmentCard(AssignmentModel assignment) {
    final displayId = assignment.orderId.length > 8
        ? assignment.orderId.substring(0, 8)
        : assignment.orderId;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 4,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Order #$displayId',
                    style:
                        const TextStyle(fontWeight: FontWeight.bold)),
                Chip(
                  label: Text(
                    assignment.status.toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12),
                  ),
                  backgroundColor: Colors.green.shade700,
                ),
              ],
            ),
            const Divider(),
            Text('Delivery Address:',
                style:
                    TextStyle(color: Colors.grey[600], fontSize: 12)),
            Text(assignment.deliveryAddress,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text('Shop: ${assignment.shopName}',
                style: TextStyle(
                    color: Colors.grey[700], fontSize: 13)),
            const SizedBox(height: 8),
            Text(
              'Total: ₹${assignment.totalAmount.toStringAsFixed(2)}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            // For ASSIGNED status, show full-width accept/reject buttons
            // For active statuses, show View Map + status update side by side
            if (assignment.status.toUpperCase() == 'ASSIGNED')
              _buildStatusButton(assignment)
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('View Map'),
                      onPressed: () => _openMap(assignment),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatusButton(assignment),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusButton(AssignmentModel assignment) {
    final s = assignment.status.toUpperCase();

    if (s == 'ASSIGNED') {
      // Rider hasn't accepted yet — show Accept/Reject
      return Row(
        children: [
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _respondToAssignment(assignment.orderId, 'REJECTED'),
              child: const Text('Reject'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _respondToAssignment(assignment.orderId, 'ACCEPTED'),
              child: const Text('Accept'),
            ),
          ),
        ],
      );
    }

    String nextStatus = '';
    String buttonText = '';

    if (s == 'ACCEPTED') {
      nextStatus = 'picked';
      buttonText = 'Mark Picked Up';
    } else if (s == 'PICKED' || s == 'IN_TRANSIT') {
      nextStatus = 'delivered';
      buttonText = 'Mark Delivered';
    } else {
      return const SizedBox.shrink();
    }

    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      onPressed: () => _updateOrderStatus(assignment.orderId, nextStatus),
      child: Text(buttonText),
    );
  }

  Future<void> _respondToAssignment(String orderId, String status) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.put(
        '/orders/$orderId/accept-rider',
        {'status': status},
      );
      if (response.statusCode >= 300) {
        throw Exception('Server error ${response.statusCode}');
      }
      ref.invalidate(activeAssignmentsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _updateOrderStatus(
      String orderId, String status) async {
    try {
      final repo = ref.read(assignmentRepositoryProvider);
      await repo.updateStatus(orderId, status);
      ref.invalidate(activeAssignmentsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}
