import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/features/auth/data/auth_repository.dart';

final authStateProvider = NotifierProvider<AuthNotifier, bool>(AuthNotifier.new);

class AuthNotifier extends Notifier<bool> {
  @override
  bool build() {
    _checkStatus();
    return false; // Initial state
  }

  Future<void> _checkStatus() async {
    final repo = ref.read(authRepositoryProvider);
    state = await repo.isLoggedIn();
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String shopName,
    required String phone,
    required String address,
    required String category,
    String? coordinates,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.signUp(
      email: email,
      password: password,
      shopName: shopName,
      phone: phone,
      address: address,
      category: category,
      coordinates: coordinates,
    );
    state = true;
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.signIn(email: email, password: password);
    state = true;
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logout();
    state = false;
  }
}
