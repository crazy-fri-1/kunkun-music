import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// 纯视觉黑胶唱片外框（开槽纹理 + 中心留白给头像/封面），不含业务状态。
class VinylDiscFrame extends StatelessWidget {
  const VinylDiscFrame({
    super.key,
    required this.size,
    required this.child,
    this.showSpindle = true,
    this.outerGlow = true,
  });

  final double size;
  final Widget child;
  final bool showSpindle;
  final bool outerGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: outerGlow
            ? [
                BoxShadow(
                  color: const Color(0xFF191C44).withValues(
                    alpha: Theme.of(context).brightness == Brightness.dark
                        ? .55
                        : .32,
                  ),
                  blurRadius: size * .36,
                  spreadRadius: -size * .12,
                  offset: Offset(0, size * .18),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        painter: VinylGroovesPainter(
          bodyColor: UdPalette.vinylBody(context),
          ringColor: const Color(0xFF2D3042),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            child,
            if (showSpindle)
              Container(
                width: size * .073,
                height: size * .073,
                decoration: BoxDecoration(
                  color: UdPalette.cardBg(context),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class VinylGroovesPainter extends CustomPainter {
  const VinylGroovesPainter({
    this.bodyColor = const Color(0xFF1D1F2B),
    this.ringColor = const Color(0xFF2B2F40),
  });

  final Color bodyColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(center, radius, Paint()..color = bodyColor);

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * .016).clamp(.8, 1.8)
      ..color = ringColor;
    for (var r = radius * .56; r < radius - 1.5; r += radius * .034) {
      canvas.drawCircle(center, r, groovePaint);
    }

    final sheenPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.white.withValues(alpha: .16),
          Colors.transparent,
          Colors.transparent,
          Colors.white.withValues(alpha: .14),
          Colors.transparent,
          Colors.white.withValues(alpha: .16),
        ],
        stops: const [0, .1, .38, .5, .82, 1],
      ).createShader(rect);
    canvas.drawCircle(center, radius, sheenPaint);
  }

  @override
  bool shouldRepaint(covariant VinylGroovesPainter oldDelegate) =>
      oldDelegate.bodyColor != bodyColor || oldDelegate.ringColor != ringColor;
}
