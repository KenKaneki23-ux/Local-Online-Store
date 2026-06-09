import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rider_app/features/profile/presentation/providers/rider_profile_provider.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';
import 'package:rider_app/features/auth/presentation/providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _bankAccountController = TextEditingController();
  final _ifscController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadBankDetails();
  }

  Future<void> _loadBankDetails() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _bankAccountController.text = prefs.getString('bank_account') ?? '';
        _ifscController.text = prefs.getString('bank_ifsc') ?? '';
      });
    }
  }

  @override
  void dispose() {
    _bankAccountController.dispose();
    _ifscController.dispose();
    super.dispose();
  }

  Future<void> _saveBankDetails() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bank_account', _bankAccountController.text.trim());
    await prefs.setString('bank_ifsc', _ifscController.text.trim());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bank details saved successfully!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(riderProfileProvider);
    final assignmentsAsync = ref.watch(activeAssignmentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile & Earnings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Section
                Row(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: const Icon(Icons.person, size: 40, color: Colors.green),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile['name'] ?? 'Rider Name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                          Text(profile['email'] ?? 'rider@example.com', style: const TextStyle(color: Colors.grey)),
                          Text(profile['phone'] ?? '+1234567890', style: const TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Wallet Card
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.green.shade50,
                      child: const Icon(Icons.account_balance_wallet, color: Colors.green),
                    ),
                    title: const Text('My Wallet & Payouts', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('View available earnings and withdraw funds.'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                    onTap: () => context.push('/wallet'),
                  ),
                ),
                const SizedBox(height: 32),
                
                // Bank Details Section
                const Text('Bank Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                TextField(
                  controller: _bankAccountController,
                  decoration: const InputDecoration(
                    labelText: 'Account Number',
                    prefixIcon: Icon(Icons.account_balance),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _ifscController,
                  decoration: const InputDecoration(
                    labelText: 'Routing Number / IFSC',
                    prefixIcon: Icon(Icons.numbers),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    onPressed: _saveBankDetails,
                    child: const Text('Save Bank Details'),
                  ),
                ),
                const SizedBox(height: 32),

                // Delivery History Section
                const Text('Delivery History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                assignmentsAsync.when(
                  data: (assignments) {
                    // For history, we would normally fetch completed orders from backend.
                    // Since activeAssignmentsProvider only fetches ACTIVE ones, this might be empty.
                    // But we'll display a placeholder history list for the MVP.
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 3, // Dummy history items
                      itemBuilder: (context, index) {
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Colors.green,
                            child: Icon(Icons.check, color: Colors.white),
                          ),
                          title: Text('Order #100${index + 1}'),
                          subtitle: const Text('Delivered successfully'),
                          trailing: const Text('+\$5.50', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                        );
                      },
                    );
                  },
                  loading: () => const CircularProgressIndicator(),
                  error: (err, stack) => Text('Error: $err'),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }
}
