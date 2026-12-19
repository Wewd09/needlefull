import 'package:flutter/material.dart';

/// Layered flowing silk-wave & geometric background inspired by the
/// coral-gold-teal wave artwork.
class ExtravagantBackground extends StatelessWidget {
  final Widget child;
  final bool subtle;

  const ExtravagantBackground({
    super.key,
    required this.child,
    this.subtle = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _WaveShapesPainter(isDark: isDark, subtle: subtle),
        ),
        child,
      ],
    );
  }
}

class _WaveShapesPainter extends CustomPainter {
  final bool isDark;
  final bool subtle;

  const _WaveShapesPainter({required this.isDark, required this.subtle});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final alpha = subtle ? (isDark ? 0.16 : 0.18) : (isDark ? 0.72 : 1.0);

    // Base warm gradient sky (coral -> apricot -> champagne cream).
    final baseRect = Offset.zero & size;
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                const Color(0xFF421A1B).withValues(alpha: alpha),
                const Color(0xFF4D3418).withValues(alpha: alpha),
                const Color(0xFF0A2E2D).withValues(alpha: alpha),
              ]
            : [
                const Color(0xFFEE6A59).withValues(alpha: alpha),
                const Color(0xFFF9C580).withValues(alpha: alpha),
                const Color(0xFFFFF3CC).withValues(alpha: alpha),
              ],
      ).createShader(baseRect);
    canvas.drawRect(baseRect, basePaint);

    // Soft floating geometric orbs for depth.
    final orbPaint1 = Paint()
      ..color = const Color(0xFFF8B878).withValues(alpha: alpha * 0.35);
    canvas.drawCircle(Offset(w * 0.85, h * 0.12), w * 0.24, orbPaint1);

    final orbPaint2 = Paint()
      ..color = const Color(0xFFE35D52).withValues(alpha: alpha * 0.28);
    canvas.drawCircle(Offset(w * 0.12, h * 0.26), w * 0.18, orbPaint2);

    // Flowing layered ribbon waves (top warm ribbons -> bottom emerald teal).
    _drawWaveBand(
      canvas,
      size,
      baseY: h * 0.22,
      amp1: h * 0.06,
      amp2: h * 0.04,
      color: (isDark ? const Color(0xFF7D2E27) : const Color(0xFFF59A6E))
          .withValues(alpha: alpha * 0.65),
    );

    _drawWaveBand(
      canvas,
      size,
      baseY: h * 0.38,
      amp1: h * 0.07,
      amp2: -h * 0.05,
      color: (isDark ? const Color(0xFF6E4B23) : const Color(0xFFFCE0A2))
          .withValues(alpha: alpha * 0.72),
    );

    _drawWaveBand(
      canvas,
      size,
      baseY: h * 0.54,
      amp1: -h * 0.06,
      amp2: h * 0.06,
      color: (isDark ? const Color(0xFF1A5752) : const Color(0xFF98DED1))
          .withValues(alpha: alpha * 0.75),
    );

    _drawWaveBand(
      canvas,
      size,
      baseY: h * 0.68,
      amp1: h * 0.08,
      amp2: -h * 0.06,
      color: (isDark ? const Color(0xFF114744) : const Color(0xFF47B8A6))
          .withValues(alpha: alpha * 0.85),
    );

    _drawWaveBand(
      canvas,
      size,
      baseY: h * 0.82,
      amp1: -h * 0.05,
      amp2: h * 0.05,
      color: (isDark ? const Color(0xFF0A3230) : const Color(0xFF127A73))
          .withValues(alpha: alpha * 0.92),
    );
  }

  void _drawWaveBand(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double amp1,
    required double amp2,
    required Color color,
  }) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, baseY)
      ..cubicTo(
        w * 0.28,
        baseY + amp1,
        w * 0.62,
        baseY + amp2,
        w,
        baseY - amp1 * 0.6,
      )
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _WaveShapesPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.subtle != subtle;
}
