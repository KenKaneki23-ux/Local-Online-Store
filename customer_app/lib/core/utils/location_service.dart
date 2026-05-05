import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LocationPermissionState { granted, denied, deniedForever, serviceDisabled }

final locationProvider = FutureProvider<Position?>((ref) async {
  bool serviceEnabled;
  LocationPermission permission;

  serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) return null;
  }

  if (permission == LocationPermission.deniedForever) return null;

  return await Geolocator.getCurrentPosition();
});

final locationPermissionStateProvider = FutureProvider<LocationPermissionState>((ref) async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return LocationPermissionState.serviceDisabled;

  final permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.deniedForever) {
    return LocationPermissionState.deniedForever;
  }
  if (permission == LocationPermission.denied) {
    return LocationPermissionState.denied;
  }
  return LocationPermissionState.granted;
});
