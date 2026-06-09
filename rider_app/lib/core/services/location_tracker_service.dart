import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:rider_app/features/auth/data/auth_repository.dart';

class LocationTrackerService {
  final AuthRepository _authRepo;
  Timer? _timer;

  LocationTrackerService(this._authRepo);

  void startTracking() {
    if (_timer != null && _timer!.isActive) return;

    // Send location every 30 seconds
    _timer = Timer.periodic(const Duration(seconds: 30), (timer) async {
      try {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) return;

        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          return;
        }

        final position = await Geolocator.getCurrentPosition();
        final coordinates = '${position.latitude},${position.longitude}';

        if (_timer == null || !_timer!.isActive) return; // Prevent race conditions

        await _authRepo.updateStatus(currentLocation: coordinates);
        print('Location updated to backend: $coordinates');
      } catch (e) {
        print('Failed to send live location: $e');
      }
    });
  }

  void stopTracking() {
    _timer?.cancel();
    _timer = null;
  }
}

final locationTrackerProvider = Provider((ref) {
  return LocationTrackerService(ref.read(authRepositoryProvider));
});
