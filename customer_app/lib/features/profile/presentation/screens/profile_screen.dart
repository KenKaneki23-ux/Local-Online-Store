import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api_client.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _profile;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.get('/auth/me');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _profile = data['profile'];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Failed to load profile.';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    final apiClient = ref.read(apiClientProvider);
    await apiClient.clearToken();
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_errorMessage!),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _fetchProfile,
                        child: const Text('Retry'),
                      )
                    ],
                  ),
                )
              : _profile == null
                  ? const Center(child: Text('Profile data not available.'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const CircleAvatar(
                            radius: 50,
                            child: Icon(Icons.person, size: 50),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _profile!['name'] ?? 'No Name',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _profile!['email'] ?? 'No Email',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _profile!['phone']?.isNotEmpty == true ? _profile!['phone'] : 'No Phone Provided',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 40),
                          
                          // Actions
                          ListTile(
                            leading: const Icon(Icons.location_on_outlined),
                            title: const Text('Manage Addresses'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              context.push('/addresses');
                            },
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                          ),
                          const SizedBox(height: 16),
                          ListTile(
                            leading: const Icon(Icons.receipt_long),
                            title: const Text('Order History'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              context.push('/orders');
                            },
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                          ),
                          const SizedBox(height: 40),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _logout,
                              icon: const Icon(Icons.logout),
                              label: const Text('Logout'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context).colorScheme.error,
                                side: BorderSide(color: Theme.of(context).colorScheme.error),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
    );
  }
}
