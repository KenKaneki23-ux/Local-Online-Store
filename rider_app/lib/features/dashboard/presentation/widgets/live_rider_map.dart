import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../../assignments/presentation/providers/assignments_provider.dart';
import '../../../map/presentation/providers/map_provider.dart';
import '../../../assignments/models/assignment_model.dart';

class LiveRiderMap extends ConsumerStatefulWidget {
  const LiveRiderMap({super.key});

  @override
  ConsumerState<LiveRiderMap> createState() => _LiveRiderMapState();
}

class _LiveRiderMapState extends ConsumerState<LiveRiderMap> {
  gm.GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionSub;
  ll.LatLng? _currentPosition;
  bool _permissionDenied = false;
  bool _isFirstPosition = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initLocation();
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
      if (mounted) setState(() => _permissionDenied = true);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _permissionDenied = true);
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        final currentPos = ll.LatLng(pos.latitude, pos.longitude);
        setState(() {
          _currentPosition = currentPos;
        });
        ref.read(mapProvider.notifier).updateRiderPosition(currentPos);

        final assignmentsAsync = ref.read(activeAssignmentsProvider);
        AssignmentModel? activeAssignment;
        if (assignmentsAsync.hasValue && assignmentsAsync.value!.isNotEmpty) {
          activeAssignment = assignmentsAsync.value!.first;
        }
        _loadRoute(currentPos, activeAssignment);
      }
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(distanceFilter: 10),
    ).listen((position) {
      final newPos = ll.LatLng(position.latitude, position.longitude);
      if (mounted) {
        setState(() {
          _currentPosition = newPos;
        });
        ref.read(mapProvider.notifier).updateRiderPosition(newPos);
        
        final assignmentsAsync = ref.read(activeAssignmentsProvider);
        AssignmentModel? activeAssignment;
        if (assignmentsAsync.hasValue && assignmentsAsync.value!.isNotEmpty) {
          activeAssignment = assignmentsAsync.value!.first;
        }
        
        _loadRoute(newPos, activeAssignment);
        
        if (_isFirstPosition) {
          _isFirstPosition = false;
          _fitBounds(newPos, activeAssignment);
        }
      }
    });
  }

  void _loadRoute(ll.LatLng? riderPos, AssignmentModel? assignment) {
    if (assignment == null) return;
    
    final status = assignment.status.toUpperCase();
    final shopLatLng = assignment.shopLatLng;
    final deliveryLatLng = assignment.deliveryLatLng;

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
    }
  }

  void _fitBounds(ll.LatLng riderPos, AssignmentModel? assignment) {
    if (_mapController == null) return;

    if (assignment == null) {
      _mapController!.animateCamera(gm.CameraUpdate.newLatLngZoom(_toGmLatLng(riderPos), 15));
      return;
    }

    final status = assignment.status.toUpperCase();
    final target = (status == 'ACCEPTED') 
        ? assignment.shopLatLng 
        : assignment.deliveryLatLng;

    if (target != null) {
      final gmRider = _toGmLatLng(riderPos);
      final gmTarget = _toGmLatLng(target);
      
      final gm.LatLngBounds bounds;
      if (gmRider.latitude > gmTarget.latitude) {
        bounds = gm.LatLngBounds(
          southwest: gm.LatLng(gmTarget.latitude, gmRider.longitude > gmTarget.longitude ? gmTarget.longitude : gmRider.longitude),
          northeast: gm.LatLng(gmRider.latitude, gmRider.longitude > gmTarget.longitude ? gmRider.longitude : gmTarget.longitude),
        );
      } else {
        bounds = gm.LatLngBounds(
          southwest: gm.LatLng(gmRider.latitude, gmRider.longitude > gmTarget.longitude ? gmTarget.longitude : gmRider.longitude),
          northeast: gm.LatLng(gmTarget.latitude, gmRider.longitude > gmTarget.longitude ? gmRider.longitude : gmTarget.longitude),
        );
      }
      
      _mapController!.animateCamera(gm.CameraUpdate.newLatLngBounds(bounds, 40));
    } else {
      _mapController!.animateCamera(gm.CameraUpdate.newLatLngZoom(_toGmLatLng(riderPos), 15));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_permissionDenied) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text('Location permission is required for the live map.'),
        ),
      );
    }

    if (_currentPosition == null) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final mapState = ref.watch(mapProvider);
    final assignmentsAsync = ref.watch(activeAssignmentsProvider);
    AssignmentModel? activeAssignment;
    if (assignmentsAsync.hasValue && assignmentsAsync.value!.isNotEmpty) {
      activeAssignment = assignmentsAsync.value!.first;
    }
    
    // Auto-load route if assignment changes
    ref.listen(activeAssignmentsProvider, (previous, next) {
      if (next.hasValue && next.value!.isNotEmpty) {
        final newAssignment = next.value!.first;
        final oldAssignment = previous?.value?.firstOrNull;
        if (oldAssignment?.orderId != newAssignment.orderId || oldAssignment?.status != newAssignment.status) {
          _loadRoute(_currentPosition, newAssignment);
          _fitBounds(_currentPosition!, newAssignment);
        }
      }
    });

    final polylinePoints = mapState.value?.route?.decodedPolyline ?? <ll.LatLng>[];
    final status = activeAssignment?.status.toUpperCase() ?? '';

    final gm.Polyline routePolyline = gm.Polyline(
      polylineId: const gm.PolylineId('route'),
      color: Colors.green.shade700,
      width: 4,
      points: polylinePoints.map((p) => _toGmLatLng(p)).toList(),
    );

    final Set<gm.Marker> markers = {};

    if (activeAssignment != null && status == 'ACCEPTED' && activeAssignment.shopLatLng != null) {
      markers.add(
        gm.Marker(
          markerId: const gm.MarkerId('shop'),
          position: _toGmLatLng(activeAssignment.shopLatLng!),
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueGreen),
        )
      );
    }
    
    if (activeAssignment != null && (status == 'PICKED' || status == 'IN_TRANSIT') && activeAssignment.deliveryLatLng != null) {
      markers.add(
        gm.Marker(
          markerId: const gm.MarkerId('customer'),
          position: _toGmLatLng(activeAssignment.deliveryLatLng!),
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueRed),
        )
      );
    }

    markers.add(
      gm.Marker(
        markerId: const gm.MarkerId('rider'),
        position: _toGmLatLng(_currentPosition!),
        icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueBlue),
      )
    );

    return Container(
      height: 250,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: gm.GoogleMap(
        initialCameraPosition: gm.CameraPosition(
          target: _toGmLatLng(_currentPosition!),
          zoom: 15,
        ),
        onMapCreated: (controller) {
          _mapController = controller;
          if (activeAssignment != null) {
            _fitBounds(_currentPosition!, activeAssignment);
          }
        },
        markers: markers,
        polylines: {if (polylinePoints.isNotEmpty && activeAssignment != null) routePolyline},
        myLocationEnabled: false,
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
      ),
    );
  }
}
