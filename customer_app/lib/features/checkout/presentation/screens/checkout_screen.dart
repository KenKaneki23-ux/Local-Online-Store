import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../core/api_client.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/location_service.dart';
import '../../../../core/widgets/app_async_widgets.dart';
import '../../../cart/presentation/providers/cart_provider.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _addressController = TextEditingController();
  List<dynamic> _savedAddresses = [];
  bool _isLoadingAddresses = true;
  String? _addressError;
  String? _deliveryCoordinates; // "lat,lng" captured from device GPS or saved address
  String? _selectedSavedAddressText;

  @override
  void initState() {
    super.initState();
    _fetchAddresses();
    _captureGpsCoordinates();
    _addressController.addListener(_onAddressChanged);
  }

  void _onAddressChanged() {
    if (_selectedSavedAddressText != null &&
        _addressController.text != _selectedSavedAddressText) {
      setState(() {
        _selectedSavedAddressText = null;
        _deliveryCoordinates = null; // Clear so the backend geocodes the typed address
      });
    }
  }

  /// Silently capture the device GPS in the background.
  /// Stored in [_deliveryCoordinates] and sent with the order.
  Future<void> _captureGpsCoordinates() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) return;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) {
        // Only override if they haven't selected a saved address yet
        if (_selectedSavedAddressText == null) {
          setState(() {
            _deliveryCoordinates = '${position.latitude},${position.longitude}';
          });
        }
      }
    } catch (_) {
      // GPS capture is best-effort — silently ignore failures
    }
  }

  Future<void> _fetchAddresses() async {
    setState(() {
      _isLoadingAddresses = true;
      _addressError = null;
    });
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.get('/addresses');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) setState(() { _savedAddresses = data; _isLoadingAddresses = false; });
      } else {
        if (mounted) setState(() { _isLoadingAddresses = false; });
      }
    } catch (e) {
      if (mounted) setState(() { _addressError = 'Could not load saved addresses.'; _isLoadingAddresses = false; });
    }
  }

  @override
  void dispose() {
    _addressController.removeListener(_onAddressChanged);
    _addressController.dispose();
    super.dispose();
  }

  void _continueToConfirmation() {
    final cartItems = ref.read(cartProvider);
    final address = _addressController.text.trim();

    if (cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your cart is empty. Add items before checkout.')),
      );
      return;
    }

    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a delivery address to continue.')),
      );
      return;
    }

    final amountToPay = ref.read(cartProvider.notifier).totalAmount + 5.0;
    context.push('/cart/checkout/payment', extra: {
      'amount': amountToPay,
      'deliveryAddress': address,
      // Pass GPS coordinates if we captured them
      if (_deliveryCoordinates != null) 'deliveryCoordinates': _deliveryCoordinates,
    });
  }

  Widget _buildLocationBanner(LocationPermissionState state) {
    switch (state) {
      case LocationPermissionState.granted:
        return const SizedBox.shrink();
      case LocationPermissionState.serviceDisabled:
        return _BannerTile(
          icon: Icons.location_off,
          color: Colors.orange,
          message: 'Location services are disabled. Enter your address manually below.',
        );
      case LocationPermissionState.denied:
        return _BannerTile(
          icon: Icons.location_disabled,
          color: Colors.blue,
          message: 'Location permission not granted. Enter your address manually.',
          actionLabel: 'Grant',
          onAction: () async {
            await Geolocator.requestPermission();
            ref.invalidate(locationPermissionStateProvider);
          },
        );
      case LocationPermissionState.deniedForever:
        return _BannerTile(
          icon: Icons.location_off,
          color: Colors.red,
          message: 'Location permission is permanently denied. Enter your address manually.',
          actionLabel: 'Settings',
          onAction: () => Geolocator.openAppSettings(),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final total = ref.read(cartProvider.notifier).totalAmount;
    final permissionAsync = ref.watch(locationPermissionStateProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Location permission banner
            permissionAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (state) => _buildLocationBanner(state),
            ),

            const Text('Delivery Address',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            if (_isLoadingAddresses)
              const AppLoadingIndicator(label: 'Loading saved addresses...')
            else if (_addressError != null)
              AppErrorWidget(message: _addressError!, onRetry: _fetchAddresses)
            else if (_savedAddresses.isNotEmpty) ...[
              DropdownButtonFormField<dynamic>(
                decoration: InputDecoration(
                  labelText: 'Select Saved Address',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                isExpanded: true,
                items: _savedAddresses.map((addr) {
                  final text =
                      '${addr['street']}, ${addr['city']}, ${addr['state']} - ${addr['pincode']}';
                  return DropdownMenuItem(
                    value: text,
                    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    final text = value.toString();
                    _addressController.text = text;
                    _selectedSavedAddressText = text;
                    final selectedAddr = _savedAddresses.firstWhere(
                      (addr) =>
                          '${addr['street']}, ${addr['city']}, ${addr['state']} - ${addr['pincode']}' ==
                          text,
                      orElse: () => null,
                    );
                    if (selectedAddr != null) {
                      setState(() {
                        _deliveryCoordinates = selectedAddr['coordinates'];
                      });
                    }
                  }
                },
              ),
              const SizedBox(height: 16),
              const Center(
                  child: Text('OR',
                      style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
              const SizedBox(height: 16),
            ],

            TextField(
              controller: _addressController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Enter your full delivery address',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 32),

            // Order Summary
            const Text('Order Summary',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Items Total:'),
                Text(formatCurrency(total)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Delivery Fee:'),
                Text(formatCurrency(5.0)),
              ],
            ),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Grand Total:', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(formatCurrency(total + 5.0),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 48),
            ElevatedButton(
              onPressed: cartItems.isEmpty ? null : _continueToConfirmation,
              style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
              child: const Text('Review Order', style: TextStyle(fontSize: 16)),
            )
          ],
        ),
      ),
    );
  }
}

/// Small banner tile used in the checkout screen for location states.
class _BannerTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _BannerTile({
    required this.icon,
    required this.color,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: TextStyle(fontSize: 13, color: color.withAlpha(220))),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: color,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}
