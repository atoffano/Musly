import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Vector ListenBrainz logo badge (indigo/orange split hexagon emblem).
class ListenBrainzLogo extends StatelessWidget {
  final double size;

  const ListenBrainzLogo({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: _ListenBrainzLogoPainter(),
      ),
    );
  }
}

class _ListenBrainzLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final r = math.min(w, h) * 0.48;

    // Pointy-top hexagon vertices
    final top = Offset(cx, cy - r);
    final topRight = Offset(cx + r * 0.866, cy - r * 0.5);
    final bottomRight = Offset(cx + r * 0.866, cy + r * 0.5);
    final bottom = Offset(cx, cy + r);
    final bottomLeft = Offset(cx - r * 0.866, cy + r * 0.5);
    final topLeft = Offset(cx - r * 0.866, cy - r * 0.5);

    // Left half — ListenBrainz deep indigo
    final leftPaint = Paint()
      ..color = const Color(0xFF353070)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final leftPath = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottomLeft.dx, bottomLeft.dy)
      ..lineTo(topLeft.dx, topLeft.dy)
      ..close();
    canvas.drawPath(leftPath, leftPaint);

    // Right half — ListenBrainz warm orange
    final rightPaint = Paint()
      ..color = const Color(0xFFEB743B)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final rightPath = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(topRight.dx, topRight.dy)
      ..lineTo(bottomRight.dx, bottomRight.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..close();
    canvas.drawPath(rightPath, rightPaint);

    // Subtle white inner equalizer bars for readability at small sizes
    final barPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final barWidth = w * 0.09;
    final barRadius = Radius.circular(barWidth / 2);

    final bars = [
      Rect.fromCenter(center: Offset(cx - w * 0.16, cy), width: barWidth, height: h * 0.28),
      Rect.fromCenter(center: Offset(cx, cy), width: barWidth, height: h * 0.44),
      Rect.fromCenter(center: Offset(cx + w * 0.16, cy), width: barWidth, height: h * 0.28),
    ];
    for (final rect in bars) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, barRadius), barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
