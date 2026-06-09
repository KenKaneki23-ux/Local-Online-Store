import 'package:flutter/material.dart';

/// Visually distinct marker for the shop (pickup) location.
/// Requirements: 1.3, 1.5
class PickupMarker extends StatelessWidget {
  const PickupMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return _MarkerPin(
      icon: Icons.store,
      color: Colors.green,
      label: 'Pickup',
    );
  }
}

/// Visually distinct marker for the customer delivery (dropoff) location.
/// Requirements: 1.4, 1.5
class DropoffMarker extends StatelessWidget {
  const DropoffMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return _MarkerPin(
      icon: Icons.location_on,
      color: Colors.red,
      label: 'Dropoff',
    );
  }
}

/// "You are here" marker for the rider's live GPS position.
/// Requirement 4.1
class RiderMarker extends StatelessWidget {
  const RiderMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.blue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.4),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
      child: const Icon(Icons.navigation, color: Colors.white, size: 20),
    );
  }
}

class _MarkerPin extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _MarkerPin({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.4),
                blurRadius: 6,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        CustomPaint(
          size: const Size(12, 8),
          painter: _TrianglePainter(color: color),
        ),
      ],
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  const _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}
