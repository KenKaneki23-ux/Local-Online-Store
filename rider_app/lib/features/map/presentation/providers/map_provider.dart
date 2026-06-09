import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:rider_app/features/map/data/routing_service.dart';
import 'package:rider_app/features/map/models/route_result.dart';

/// Holds the state for the map screen.
///
/// Requirements: 2.1, 2.7, 4.1, 4.3
class MapState {
  final RouteResult? route;
  final LatLng? riderPosition;
  final bool isLoadingRoute;
  final String? errorMessage;

  const MapState({
    this.route,
    this.riderPosition,
    this.isLoadingRoute = false,
    this.errorMessage,
  });

  MapState copyWith({
    RouteResult? route,
    LatLng? riderPosition,
    bool? isLoadingRoute,
    String? errorMessage,
    bool clearError = false,
    bool clearRoute = false,
  }) {
    return MapState(
      route: clearRoute ? null : (route ?? this.route),
      riderPosition: riderPosition ?? this.riderPosition,
      isLoadingRoute: isLoadingRoute ?? this.isLoadingRoute,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages map state: route loading and live rider position updates.
///
/// Requirements: 2.1, 2.7, 4.1, 4.3
class MapNotifier extends AsyncNotifier<MapState> {
  @override
  Future<MapState> build() async {
    return const MapState();
  }

  // Helper: get current MapState value safely (riverpod 3.x uses .value not .valueOrNull)
  MapState get _current => state.value ?? const MapState();

  /// Fetches the driving route between [origin] and [destination].
  /// On success, updates state with the [RouteResult].
  /// On failure, updates state with an error message (map still shows markers).
  Future<void> loadRoute(LatLng origin, LatLng destination) async {
    state = AsyncData(
      _current.copyWith(
        isLoadingRoute: true,
        clearError: true,
      ),
    );

    try {
      final routingService = ref.read(routingServiceProvider);
      final result =
          await routingService.fetchRoute(origin: origin, destination: destination);

      state = AsyncData(
        _current.copyWith(
          route: result,
          isLoadingRoute: false,
        ),
      );
    } catch (e) {
      state = AsyncData(
        _current.copyWith(
          isLoadingRoute: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
          clearRoute: true,
        ),
      );
    }
  }

  /// Updates the rider's live GPS position on the map.
  /// Requirement 4.3
  void updateRiderPosition(LatLng position) {
    state = AsyncData(_current.copyWith(riderPosition: position));
  }
}

final mapProvider =
    AsyncNotifierProvider<MapNotifier, MapState>(MapNotifier.new);
