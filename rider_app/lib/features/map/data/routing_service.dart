import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:rider_app/core/api_client.dart';
import 'package:rider_app/features/map/models/route_result.dart';

/// Fetches a driving route from the backend OSRM proxy endpoint.
///
/// Requirements: 2.1, 2.3
class RoutingService {
  final ApiClient _apiClient;

  RoutingService(this._apiClient);

  /// Calls GET /api/routing/route?origin=<lat,lng>&destination=<lat,lng>
  /// and returns a [RouteResult].
  ///
  /// Throws an [Exception] on HTTP error or if the response is malformed.
  Future<RouteResult> fetchRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final originParam = '${origin.latitude},${origin.longitude}';
    final destinationParam =
        '${destination.latitude},${destination.longitude}';

    final response = await _apiClient
        .get('/routing/route?origin=$originParam&destination=$destinationParam');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return RouteResult.fromJson(json);
    }

    // Surface the backend error message if available
    String errorMessage = 'Routing service unavailable. Please try again.';
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['error'] != null) {
        errorMessage = body['error'].toString();
      }
    } catch (_) {}

    throw Exception(errorMessage);
  }
}

final routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService(ref.read(apiClientProvider));
});
