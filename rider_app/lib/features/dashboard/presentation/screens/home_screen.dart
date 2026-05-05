import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:rider_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:rider_app/features/profile/presentation/providers/rider_profile_provider.dart';
import 'package:rider_app/core/services/push_notification_service.dart';
import 'package:rider_app/features/assignments/presentation/providers/incoming_assignment_provider.dart';
import 'package:rider_app/features/assignments/presentation/widgets/incoming_assignment_dialog.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';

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
    // Initialize Push Notifications when Home Screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(pushNotificationServiceProvider).init();
    });
  }

  Future<void> _toggleStatus(bool currentStatus) async {
    setState(() => _isLoadingStatus = true);
    try {
      String? coordinates;
      if (!currentStatus) {
        // Going online - request permissions and get location
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          throw Exception('Location services are disabled.');
        }

        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) {
            throw Exception('Location permissions are denied');
          }
        }
        
        if (permission == LocationPermission.deniedForever) {
          throw Exception('Location permissions are permanently denied, we cannot request permissions.');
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingStatus = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Listen for incoming assignments and show dialog
    ref.listen<Map<String, dynamic>?>(incomingAssignmentProvider, (previous, next) {
      if (next != null && (previous == null || previous['orderId'] != next['orderId'])) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => IncomingAssignmentDialog(assignmentData: next),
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
            icon: const Icon(Icons.person),
            onPressed: () {
              context.push('/profile');
            },
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(riderProfileProvider);
            },
            child: ListView(
              padding: const EdgeInsets.all(24.0),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(
                        Icons.person,
                        size: 30,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello, ${profile['name'] ?? 'Rider'}!',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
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
                          activeColor: Colors.green,
                        ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Active Deliveries',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                _buildActiveAssignments(),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error loading profile: $err')),
      ),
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
                  Text('No active assignments', style: TextStyle(color: Colors.grey, fontSize: 18)),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: assignments.length,
          itemBuilder: (context, index) {
            final assignment = assignments[index];
            final order = assignment['order'] ?? assignment; // Fallback if structure is flat
            final rawId = (order['orderId'] ?? order['id'] ?? 'unknown').toString();
            final displayId = rawId.length > 8 ? rawId.substring(0, 8) : rawId;
            
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Order #$displayId', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Chip(
                          label: Text((order['status'] ?? 'unknown').toString().toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12)),
                          backgroundColor: Colors.teal,
                        ),
                      ],
                    ),
                    const Divider(),
                    Text('Delivery Address:', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    Text(order['deliveryAddress'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    Text('Total: \$${order['totalAmount']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    _buildStatusButtons(order),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text('Error: $err')),
    );
  }

  Widget _buildStatusButtons(Map<String, dynamic> order) {
    final s = (order['status'] as String? ?? '').toUpperCase();
    String nextStatus = '';
    String buttonText = '';

    if (s == 'ACCEPTED') {
      nextStatus = 'PICKED_UP';
      buttonText = 'Mark as Picked Up';
    } else if (s == 'PICKED' || s == 'IN_TRANSIT') {
      nextStatus = 'DELIVERED';
      buttonText = 'Mark as Delivered';
    } else {
      return const SizedBox.shrink(); // Unknown or completed status
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: () => _updateOrderStatus(order['orderId'], nextStatus),
        child: Text(buttonText),
      ),
    );
  }

  Future<void> _updateOrderStatus(String orderId, String status) async {
    try {
      final repo = ref.read(assignmentRepositoryProvider);
      await repo.updateStatus(orderId, status);
      ref.invalidate(activeAssignmentsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}
