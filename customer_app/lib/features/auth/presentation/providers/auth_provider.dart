import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/auth_repository.dart';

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
    required String name,
    required String phone,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.signUp(
      email: email,
      password: password,
      name: name,
      phone: phone,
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
