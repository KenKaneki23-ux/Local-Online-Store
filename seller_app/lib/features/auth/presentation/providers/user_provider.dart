import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/features/auth/data/auth_repository.dart';

final userProfileProvider = FutureProvider((ref) async {
  final repo = ref.read(authRepositoryProvider);
  return await repo.getProfile();
});
