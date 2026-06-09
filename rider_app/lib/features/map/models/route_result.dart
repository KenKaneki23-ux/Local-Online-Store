import 'package:latlong2/latlong.dart';
import 'package:polyline_codec/polyline_codec.dart';

/// Holds the route data returned by GET /api/routing/route.
///
/// Requirements: 2.3, 2.4, 2.5
class RouteResult {
  /// Distance in metres.
  final double distanceMetres;

  /// Duration in seconds.
  final double durationSeconds;

  /// OSRM-encoded polyline string.
  final String encodedPolyline;

  const RouteResult({
    required this.distanceMetres,
    required this.durationSeconds,
    required this.encodedPolyline,
  });

  /// Distance in kilometres, rounded to one decimal place.
  /// Requirement 2.5 — Property 5
  double get distanceKm {
    final km = distanceMetres / 1000;
    return double.parse(km.toStringAsFixed(1));
  }

  /// Duration in whole minutes, always rounded up (ceil).
  /// Requirement 2.5 — Property 4
  int get durationMinutes => (durationSeconds / 60).ceil();

  /// Decoded list of [LatLng] points from the encoded polyline.
  /// Requirement 2.4 — Property 3
  List<LatLng> get decodedPolyline {
    final points = PolylineCodec.decode(encodedPolyline);
    return points
        .map((p) => LatLng(p[0].toDouble(), p[1].toDouble()))
        .toList();
  }

  factory RouteResult.fromJson(Map<String, dynamic> json) {
    return RouteResult(
      distanceMetres: (json['distance'] as num).toDouble(),
      durationSeconds: (json['duration'] as num).toDouble(),
      encodedPolyline: json['polyline'] as String,
    );
  }
}
