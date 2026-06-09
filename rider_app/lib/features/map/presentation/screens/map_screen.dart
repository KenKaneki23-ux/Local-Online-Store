import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:rider_app/features/assignments/models/assignment_model.dart';
import 'package:rider_app/features/map/presentation/providers/map_provider.dart';
import 'package:rider_app/features/map/presentation/widgets/route_summary_panel.dart';

/// Full-screen map showing pickup, dropoff, rider position, and route polyline.
class MapScreen extends ConsumerStatefulWidget {
  final AssignmentModel assignment;

  const MapScreen({super.key, required this.assignment});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  gm.GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionSub;
  bool _locationPermissionDenied = false;

  bool _isFirstPosition = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initLocation();
      final currentRiderPos = ref.read(mapProvider).value?.riderPosition;
      _loadRoute(currentRiderPos);
    });
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  gm.LatLng _toGmLatLng(ll.LatLng latLng) {
    return gm.LatLng(latLng.latitude, latLng.longitude);
  }

  Future<void> _initLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) setState(() => _locationPermissionDenied = true);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _locationPermissionDenied = true);
      return;
    }

    // Immediately fetch current position to show rider and load route
    try {
      final position = await Geolocator.getCurrentPosition();
      final currentPos = ll.LatLng(position.latitude, position.longitude);
      ref.read(mapProvider.notifier).updateRiderPosition(currentPos);
      _loadRoute(currentPos);

      // Fit bounds to rider and target immediately
      final status = widget.assignment.status.toUpperCase();
      final target = (status == 'ACCEPTED')
          ? widget.assignment.shopLatLng
          : widget.assignment.deliveryLatLng;
      if (target != null && mounted) {
        _isFirstPosition = false;
        _fitBounds(currentPos, target);
      }
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(distanceFilter: 10),
    ).listen((position) {
      final newPos = ll.LatLng(position.latitude, position.longitude);
      ref.read(mapProvider.notifier).updateRiderPosition(newPos);
      _loadRoute(newPos);

      // Fit bounds to rider and target on first location update
      if (_isFirstPosition) {
        _isFirstPosition = false;
        final status = widget.assignment.status.toUpperCase();
        final target = (status == 'ACCEPTED') 
            ? widget.assignment.shopLatLng 
            : widget.assignment.deliveryLatLng;
        if (target != null) {
          _fitBounds(newPos, target);
        }
      }
    });
  }

  void _loadRoute(ll.LatLng? riderPos) {
    final status = widget.assignment.status.toUpperCase();
    final shopLatLng = widget.assignment.shopLatLng;
    final deliveryLatLng = widget.assignment.deliveryLatLng;

    if (status == 'ACCEPTED') {
      final origin = riderPos ?? shopLatLng;
      if (origin != null && shopLatLng != null) {
        ref.read(mapProvider.notifier).loadRoute(origin, shopLatLng);
      }
    } else if (status == 'PICKED' || status == 'IN_TRANSIT') {
      final origin = riderPos ?? shopLatLng;
      if (origin != null && deliveryLatLng != null) {
        ref.read(mapProvider.notifier).loadRoute(origin, deliveryLatLng);
      }
    } else {
      if (shopLatLng != null && deliveryLatLng != null) {
        ref.read(mapProvider.notifier).loadRoute(shopLatLng, deliveryLatLng);
      }
    }
  }

  void _fitBounds(ll.LatLng pickup, ll.LatLng dropoff) {
    if (_mapController == null) return;
    
    final gmPickup = _toGmLatLng(pickup);
    final gmDropoff = _toGmLatLng(dropoff);
    
    final gm.LatLngBounds bounds;
    if (gmPickup.latitude > gmDropoff.latitude) {
      bounds = gm.LatLngBounds(
        southwest: gm.LatLng(gmDropoff.latitude, gmPickup.longitude > gmDropoff.longitude ? gmDropoff.longitude : gmPickup.longitude),
        northeast: gm.LatLng(gmPickup.latitude, gmPickup.longitude > gmDropoff.longitude ? gmPickup.longitude : gmDropoff.longitude),
      );
    } else {
      bounds = gm.LatLngBounds(
        southwest: gm.LatLng(gmPickup.latitude, gmPickup.longitude > gmDropoff.longitude ? gmDropoff.longitude : gmPickup.longitude),
        northeast: gm.LatLng(gmDropoff.latitude, gmPickup.longitude > gmDropoff.longitude ? gmPickup.longitude : gmDropoff.longitude),
      );
    }

    _mapController!.animateCamera(gm.CameraUpdate.newLatLngBounds(bounds, 50));
  }

  @override
  Widget build(BuildContext context) {
    final shopLatLng = widget.assignment.shopLatLng ?? const ll.LatLng(0, 0);
    final deliveryLatLng = widget.assignment.deliveryLatLng;
    final mapState = ref.watch(mapProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.assignment.shopName),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
      ),
      body: mapState.when(
        data: (state) => _buildMapBody(state, shopLatLng, deliveryLatLng),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildMapBody(
      MapState state, ll.LatLng shopLatLng, ll.LatLng? deliveryLatLng) {
    final polylinePoints = state.route?.decodedPolyline ?? <ll.LatLng>[];
    final status = widget.assignment.status.toUpperCase();

    final gm.Polyline routePolyline = gm.Polyline(
      polylineId: const gm.PolylineId('route'),
      color: Colors.green.shade700,
      width: 5,
      points: polylinePoints.map((p) => _toGmLatLng(p)).toList(),
    );

    final Set<gm.Marker> markers = {};

    if (status == 'ACCEPTED') {
      markers.add(
        gm.Marker(
          markerId: const gm.MarkerId('shop'),
          position: _toGmLatLng(shopLatLng),
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueGreen),
          infoWindow: const gm.InfoWindow(title: 'Pickup'),
        )
      );
    }
    if ((status == 'PICKED' || status == 'IN_TRANSIT') && deliveryLatLng != null) {
      markers.add(
        gm.Marker(
          markerId: const gm.MarkerId('customer'),
          position: _toGmLatLng(deliveryLatLng),
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueRed),
          infoWindow: const gm.InfoWindow(title: 'Dropoff'),
        )
      );
    }
    if (!_locationPermissionDenied && state.riderPosition != null) {
      markers.add(
        gm.Marker(
          markerId: const gm.MarkerId('rider'),
          position: _toGmLatLng(state.riderPosition!),
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueBlue),
          infoWindow: const gm.InfoWindow(title: 'You'),
        )
      );
    }

    return Stack(
      children: [
        gm.GoogleMap(
          initialCameraPosition: gm.CameraPosition(
            target: _toGmLatLng(shopLatLng),
            zoom: 13,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
            final target = (status == 'ACCEPTED') ? shopLatLng : deliveryLatLng;
            final riderPos = state.riderPosition;
            if (riderPos != null && target != null) {
              _fitBounds(riderPos, target);
            } else if (deliveryLatLng != null) {
              _fitBounds(shopLatLng, deliveryLatLng);
            } else if (riderPos != null) {
              _fitBounds(riderPos, shopLatLng);
            }
          },
          markers: markers,
          polylines: {if (polylinePoints.isNotEmpty) routePolyline},
          myLocationEnabled: false, // We render our own marker for the rider
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
        ),

        if (state.errorMessage != null)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              color: Colors.red.shade600,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        state.errorMessage!,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        if (state.route != null)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: RouteSummaryPanel(route: state.route!),
          ),

        if (state.isLoadingRoute)
          const Positioned(
            bottom: 150,
            left: 0,
            right: 0,
            child: Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
