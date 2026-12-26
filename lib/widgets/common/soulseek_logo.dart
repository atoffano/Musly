import 'package:flutter/material.dart';

/// Crisp vector Soulseek logo badge (blue circular badge with stylized white bird).
class SoulseekLogo extends StatelessWidget {
  final double size;

  const SoulseekLogo({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: _SoulseekLogoPainter(),
      ),
    );
  }
}

class _SoulseekLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;

    // Soulseek signature blue circular badge
    final bgPaint = Paint()
      ..color = const Color(0xFF1E88E5)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(center, radius, bgPaint);

    // Stylized white bird silhouette inspired by the Soulseek bird emblem
    final birdPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final path = Path()
      // Tail tip on the bottom-left
      ..moveTo(w * 0.22, h * 0.68)
      // Lower body curve to chest
      ..quadraticBezierTo(w * 0.44, h * 0.78, w * 0.64, h * 0.62)
      // Neck up to head
      ..quadraticBezierTo(w * 0.74, h * 0.54, w * 0.74, h * 0.42)
      // Beak pointing right
      ..lineTo(w * 0.84, h * 0.39)
      ..lineTo(w * 0.73, h * 0.35)
      // Top of head
      ..quadraticBezierTo(w * 0.68, h * 0.28, w * 0.60, h * 0.33)
      // Swept upper wing
      ..quadraticBezierTo(w * 0.48, h * 0.22, w * 0.30, h * 0.27)
      ..quadraticBezierTo(w * 0.38, h * 0.40, w * 0.44, h * 0.47)
      // Back to tail
      ..quadraticBezierTo(w * 0.32, h * 0.54, w * 0.22, h * 0.68)
      ..close();

    canvas.drawPath(path, birdPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
