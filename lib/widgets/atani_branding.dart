import 'package:flutter/material.dart';
import '../core/theme/atani_theme.dart';

class AtaniLeavesLogo extends StatelessWidget {
  final double size;
  const AtaniLeavesLogo({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: const _AtaniLeavesSproutPainter(),
      ),
    );
  }
}

typedef AtaniLuxuryLogo = AtaniLeavesLogo;

class _AtaniLeavesSproutPainter extends CustomPainter {
  const _AtaniLeavesSproutPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Left Leaf (Vibrant Emerald Green with Vein)
    final leftPath = Path()
      ..moveTo(w * 0.46, h * 0.88)
      ..cubicTo(w * 0.28, h * 0.82, w * 0.16, h * 0.62, w * 0.18, h * 0.44)
      ..cubicTo(w * 0.20, h * 0.30, w * 0.32, h * 0.18, w * 0.38, h * 0.16)
      ..cubicTo(w * 0.40, h * 0.30, w * 0.48, h * 0.52, w * 0.48, h * 0.70)
      ..cubicTo(w * 0.48, h * 0.80, w * 0.47, h * 0.86, w * 0.46, h * 0.88)
      ..close();

    final leftPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF0D6832), Color(0xFF16A34A), Color(0xFF22C55E)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(leftPath, leftPaint);

    // Left Leaf Vein
    final leftVein = Paint()
      ..color = const Color(0xFF86EFAC).withValues(alpha: 0.85)
      ..strokeWidth = w * 0.016
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final veinPath = Path()
      ..moveTo(w * 0.46, h * 0.86)
      ..quadraticBezierTo(w * 0.38, h * 0.54, w * 0.36, h * 0.22);
    canvas.drawPath(veinPath, leftVein);

    // 2. Center-Top Sprout Leaf (Fresh Light Lime/Mint Green)
    final centerPath = Path()
      ..moveTo(w * 0.47, h * 0.52)
      ..cubicTo(w * 0.42, h * 0.36, w * 0.46, h * 0.20, w * 0.58, h * 0.05)
      ..cubicTo(w * 0.65, h * 0.16, w * 0.67, h * 0.32, w * 0.58, h * 0.45)
      ..cubicTo(w * 0.53, h * 0.52, w * 0.48, h * 0.54, w * 0.47, h * 0.52)
      ..close();

    final centerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF16A34A), Color(0xFF4ADE80), Color(0xFF86EFAC)],
      ).createShader(Rect.fromLTWH(w * 0.35, 0, w * 0.4, h * 0.6));
    canvas.drawPath(centerPath, centerPaint);

    // 3. Right Leaf (Lush Deep Emerald Bowing Right)
    final rightPath = Path()
      ..moveTo(w * 0.48, h * 0.84)
      ..cubicTo(w * 0.49, h * 0.62, w * 0.56, h * 0.38, w * 0.84, h * 0.20)
      ..cubicTo(w * 0.94, h * 0.40, w * 0.90, h * 0.66, w * 0.78, h * 0.78)
      ..cubicTo(w * 0.68, h * 0.88, w * 0.55, h * 0.88, w * 0.48, h * 0.84)
      ..close();

    final rightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color(0xFF064E3B), Color(0xFF0D6832), Color(0xFF16A34A)],
      ).createShader(Rect.fromLTWH(w * 0.4, h * 0.2, w * 0.6, h * 0.7));
    canvas.drawPath(rightPath, rightPaint);

    // Right Leaf Highlight Edge
    final rightHighlightPath = Path()
      ..moveTo(w * 0.49, h * 0.82)
      ..cubicTo(w * 0.50, h * 0.64, w * 0.57, h * 0.42, w * 0.82, h * 0.23)
      ..cubicTo(w * 0.76, h * 0.38, w * 0.71, h * 0.58, w * 0.58, h * 0.74)
      ..close();
    final rightHighlightPaint = Paint()
      ..color = const Color(0xFF22C55E).withValues(alpha: 0.35);
    canvas.drawPath(rightHighlightPath, rightHighlightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class WatermarkLeavesPainter extends CustomPainter {
  const WatermarkLeavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Top-right delicate translucent leaf
    final trPaint = Paint()
      ..color = const Color(0xFFE2F4E7).withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    final trPath = Path()
      ..moveTo(w * 1.15, -h * 0.05)
      ..cubicTo(w * 0.75, h * 0.02, w * 0.70, h * 0.14, w * 0.85, h * 0.20)
      ..cubicTo(w * 1.05, h * 0.18, w * 1.20, h * 0.08, w * 1.15, -h * 0.05)
      ..close();
    canvas.drawPath(trPath, trPaint);

    final trVein = Paint()
      ..color = const Color(0xFFCEECD7).withValues(alpha: 0.5)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    final trVeinPath = Path()
      ..moveTo(w * 1.15, -h * 0.05)
      ..quadraticBezierTo(w * 0.92, h * 0.08, w * 0.85, h * 0.20);
    canvas.drawPath(trVeinPath, trVein);

    // 2. Bottom-left delicate translucent leaf
    final blPaint = Paint()
      ..color = const Color(0xFFE0F3E6).withValues(alpha: 0.70)
      ..style = PaintingStyle.fill;

    final blPath = Path()
      ..moveTo(-w * 0.15, h * 1.05)
      ..cubicTo(-w * 0.05, h * 0.82, w * 0.12, h * 0.70, w * 0.38, h * 0.75)
      ..cubicTo(w * 0.48, h * 0.85, w * 0.25, h * 0.98, -w * 0.15, h * 1.05)
      ..close();
    canvas.drawPath(blPath, blPaint);

    final blVein = Paint()
      ..color = const Color(0xFFC7E9D1).withValues(alpha: 0.55)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final blVeinPath = Path()
      ..moveTo(-w * 0.15, h * 1.05)
      ..quadraticBezierTo(w * 0.15, h * 0.82, w * 0.38, h * 0.75);
    canvas.drawPath(blVeinPath, blVein);

    // 3. Bottom-right subtle curved leaf
    final brPaint = Paint()
      ..color = const Color(0xFFE8F6ED).withValues(alpha: 0.60)
      ..style = PaintingStyle.fill;
    final brPath = Path()
      ..moveTo(w * 0.70, h * 1.05)
      ..cubicTo(w * 0.65, h * 0.90, w * 0.82, h * 0.80, w * 1.08, h * 0.88)
      ..cubicTo(w * 1.15, h * 0.98, w * 0.95, h * 1.05, w * 0.70, h * 1.05)
      ..close();
    canvas.drawPath(brPath, brPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AtaniLogoPainter extends CustomPainter {
  const AtaniLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final s = w < h ? w : h;
    final dx = (w - s) / 2;
    final dy = (h - s) / 2;

    canvas.save();
    canvas.translate(dx, dy);

    // Green Circle Badge
    final circlePaint = Paint()
      ..color = const Color(0xFF1EB253)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final center = Offset(s / 2, s / 2);
    final radius = s / 2;
    canvas.drawCircle(center, radius, circlePaint);

    // Scale from vector bounds (diameter 140, from 74 to 214)
    final scale = s / 140.0;
    canvas.translate(-74.0 * scale, -74.0 * scale);
    canvas.scale(scale, scale);

    final leafPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Left White Leaf
    final leftLeaf = Path()
      ..moveTo(143, 196)
      ..cubicTo(143, 185, 142, 176, 138, 168)
      ..cubicTo(131, 152, 118, 142, 113, 124)
      ..cubicTo(113, 114, 117, 105, 125, 98)
      ..cubicTo(128, 107, 137, 125, 141, 146)
      ..cubicTo(143, 158, 143, 180, 143, 196)
      ..close();
    canvas.drawPath(leftLeaf, leafPaint);

    // Right White Leaf
    final rightLeaf = Path()
      ..moveTo(145, 166)
      ..cubicTo(147, 156, 153, 142, 165, 128)
      ..cubicTo(172, 120, 176, 115, 178, 111)
      ..cubicTo(177, 120, 172, 135, 165, 146)
      ..cubicTo(159, 156, 152, 163, 145, 166)
      ..close();
    canvas.drawPath(rightLeaf, leafPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BrandMark extends StatelessWidget {
  final double size;
  final bool plain;
  const BrandMark({super.key, this.size = 38, this.plain = false});

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: AtaniLogoPainter(),
      ),
    );

    if (plain) return mark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1EB253).withValues(alpha: 0.25),
            blurRadius: size * 0.22,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: mark,
    );
  }
}
