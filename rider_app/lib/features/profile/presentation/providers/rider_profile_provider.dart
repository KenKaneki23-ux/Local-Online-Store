import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/features/auth/data/auth_repository.dart';
import 'package:rider_app/core/services/location_tracker_service.dart';

final riderProfileProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.read(authRepositoryProvider);
  return repo.getProfile();
});

final riderStatusProvider = NotifierProvider<RiderStatusNotifier, bool>(RiderStatusNotifier.new);

class RiderStatusNotifier extends Notifier<bool> {
  @override
  bool build() {
    _init();
    return false;
  }

  Future<void> _init() async {
    try {
      final profile = await ref.read(riderProfileProvider.future);
      state = profile['isOnline'] ?? false;
      if (state) {
        ref.read(locationTrackerProvider).startTracking();
      }
    } catch (e) {
      // Ignore or log error
    }
  }

  Future<void> toggleStatus(bool isOnline, {String? currentLocation}) async {
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.updateStatus(isOnline: isOnline, currentLocation: currentLocation);
      state = isOnline;
      
      if (isOnline) {
        ref.read(locationTrackerProvider).startTracking();
      } else {
        ref.read(locationTrackerProvider).stopTracking();
      }

      // Invalidate profile so it refetches
      ref.invalidate(riderProfileProvider);
    } catch (e) {
      rethrow;
    }
  }
}
