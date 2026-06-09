import 'package:flutter/material.dart';
import 'package:rider_app/features/map/models/route_result.dart';

/// Displays the route distance and duration in a bottom panel.
/// Always visible without scrolling.
///
/// Requirement 2.5
class RouteSummaryPanel extends StatelessWidget {
  final RouteResult route;

  const RouteSummaryPanel({super.key, required this.route});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _SummaryItem(
            icon: Icons.straighten,
            label: 'Distance',
            value: '${route.distanceKm} km',
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.grey[300],
          ),
          _SummaryItem(
            icon: Icons.access_time,
            label: 'Duration',
            value: '${route.durationMinutes} min',
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.green, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
      ],
    );
  }
}
