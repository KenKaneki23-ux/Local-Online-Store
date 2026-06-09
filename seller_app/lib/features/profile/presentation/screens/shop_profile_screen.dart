import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:seller_app/core/api_client.dart';
import 'package:seller_app/features/auth/presentation/providers/user_provider.dart';
import 'package:seller_app/features/auth/presentation/providers/auth_provider.dart';

class ShopProfileScreen extends ConsumerWidget {
  const ShopProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      body: userAsync.when(
        data: (user) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 50,
                backgroundColor: Color(0xFF6366F1),
                child: Icon(Icons.store, size: 50, color: Colors.white),
              ),
              const SizedBox(height: 24),
              Text(
                user['shopName'] ?? 'My Shop',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Merchant Partner',
                style: TextStyle(
                    color: Colors.grey.shade600, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),

              // Contact Information
              _buildInfoCard(
                context,
                title: 'Contact Information',
                children: [
                  _buildInfoRow(Icons.email_outlined, 'Email', user['email'] ?? 'N/A'),
                  _buildInfoRow(Icons.phone_outlined, 'Phone', user['phone'] ?? 'N/A'),
                ],
              ),
              const SizedBox(height: 16),

              // Shop Location
              _buildInfoCard(
                context,
                title: 'Shop Location',
                trailing: TextButton.icon(
                  onPressed: () => _setShopLocation(context, ref),
                  icon: const Icon(Icons.my_location, size: 16),
                  label: const Text('Set GPS'),
                ),
                children: [
                  _buildInfoRow(
                      Icons.location_on_outlined, 'Address', user['address'] ?? 'N/A'),
                  if (user['coordinates'] != null)
                    _buildInfoRow(
                        Icons.gps_fixed, 'GPS Coordinates', user['coordinates'])
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber, size: 20, color: Colors.orange),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'GPS coordinates not set. Riders won\'t be able to navigate to your shop.',
                              style: TextStyle(color: Colors.orange.shade700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Bank Details — FR-S-08
              _buildInfoCard(
                context,
                title: 'Bank Details',
                trailing: TextButton.icon(
                  onPressed: () => _showBankDetailsSheet(context, ref, user),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Edit'),
                ),
                children: [
                  _buildInfoRow(Icons.person_outline, 'Account Holder',
                      user['accountHolderName'] ?? 'Not set'),
                  _buildInfoRow(Icons.account_balance_outlined, 'Account Number',
                      user['accountNumber'] ?? 'Not set'),
                  _buildInfoRow(Icons.business_outlined, 'Bank Name',
                      user['bankName'] ?? 'Not set'),
                ],
              ),
              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _showLogoutDialog(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Logout from Portal'),
                ),
              ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading profile: $err')),
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context, {
    required String title,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.indigo),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: Colors.grey, fontSize: 12)),
                Text(value,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setShopLocation(BuildContext context, WidgetRef ref) async {
    // Check location service
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location services are disabled. Please enable them in settings.')),
        );
      }
      return;
    }

    // Check/request permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied.')),
          );
        }
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission permanently denied. Enable it in app settings.')),
        );
        await Geolocator.openAppSettings();
      }
      return;
    }

    // Show loading
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
              SizedBox(width: 12),
              Text('Getting your location...'),
            ],
          ),
          duration: Duration(seconds: 10),
        ),
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final coordinates = '${position.latitude},${position.longitude}';

      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.put('/shops/coordinates', {'coordinates': coordinates});

      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        if (response.statusCode == 200) {
          ref.invalidate(userProfileProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Shop location set to $coordinates')),
          );
        } else {
          final body = jsonDecode(response.body);
          throw Exception(body['error'] ?? 'Failed to save coordinates');
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _showBankDetailsSheet(
      BuildContext context, WidgetRef ref, Map<String, dynamic> user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: _BankDetailsForm(
          initialHolderName: user['accountHolderName'] ?? '',
          initialAccountNumber: user['accountNumber'] ?? '',
          initialBankName: user['bankName'] ?? '',
          onSaved: () => ref.invalidate(userProfileProvider),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) {
                Navigator.pop(context);
                context.go('/login');
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _BankDetailsForm extends ConsumerStatefulWidget {
  final String initialHolderName;
  final String initialAccountNumber;
  final String initialBankName;
  final VoidCallback onSaved;

  const _BankDetailsForm({
    required this.initialHolderName,
    required this.initialAccountNumber,
    required this.initialBankName,
    required this.onSaved,
  });

  @override
  ConsumerState<_BankDetailsForm> createState() => _BankDetailsFormState();
}

class _BankDetailsFormState extends ConsumerState<_BankDetailsForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _holderController;
  late TextEditingController _accountController;
  late TextEditingController _bankController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _holderController = TextEditingController(text: widget.initialHolderName);
    _accountController = TextEditingController(text: widget.initialAccountNumber);
    _bankController = TextEditingController(text: widget.initialBankName);
  }

  @override
  void dispose() {
    _holderController.dispose();
    _accountController.dispose();
    _bankController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.put('/shops/bank-details', {
        'accountHolderName': _holderController.text.trim(),
        'accountNumber': _accountController.text.trim(),
        'bankName': _bankController.text.trim(),
      });

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        widget.onSaved();
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Bank details saved successfully')),
          );
        }
      } else {
        throw Exception(body['error'] ?? 'Failed to save bank details');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Edit Bank Details',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextFormField(
              controller: _holderController,
              decoration: InputDecoration(
                labelText: 'Account Holder Name',
                prefixIcon: const Icon(Icons.person_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'All bank detail fields are required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _accountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Account Number',
                prefixIcon: const Icon(Icons.account_balance_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'All bank detail fields are required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _bankController,
              decoration: InputDecoration(
                labelText: 'Bank Name',
                prefixIcon: const Icon(Icons.business_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'All bank detail fields are required' : null,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Save Bank Details'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
