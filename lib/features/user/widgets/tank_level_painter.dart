import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';

/// Animated water tank painter.
/// [levelPercent]    current water level (0–100).
/// [animValue]       drives the fill rise (0.0 → 1.0).
/// [wavePhase]       drives wave oscillation (0.0 → 2π).
/// [levelMarkers]    custom level percentages to mark on the tank wall.
/// [motorOnPercent]  draws a red threshold marker (motor-on level).
/// [motorOffPercent] draws a green threshold marker (motor-off level).
class TankLevelPainter extends CustomPainter {
  TankLevelPainter({
    required this.levelPercent,
    required this.isValid,
    this.animValue       = 1.0,
    this.wavePhase       = 0.0,
    this.levelMarkers    = const [25, 50, 75],
    this.motorOnPercent,
    this.motorOffPercent,
  });

  final int      levelPercent;
  final bool     isValid;
  final double   animValue;
  final double   wavePhase;
  final List<int> levelMarkers;
  final int?     motorOnPercent;
  final int?     motorOffPercent;

  static const double _cornerR = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ── Empty tank background ─────────────────────────────────────
    final bgPaint = Paint()..color = AppColors.border;
    final tankRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h), const Radius.circular(_cornerR));
    canvas.drawRRect(tankRect, bgPaint);

    // ── Water fill ────────────────────────────────────────────────
    final fillFraction = isValid ? (levelPercent / 100.0) * animValue : 0.0;
    final waterH   = h * fillFraction;
    final waterTop = h - waterH;
    final fillColor = AppColors.forLevel(levelPercent);

    if (waterH > 0) {
      canvas.save();
      canvas.clipRRect(tankRect);

      // Solid water body
      canvas.drawRect(
        Rect.fromLTWH(0, waterTop + 8, w, waterH),
        Paint()..color = fillColor.withValues(alpha: 0.80),
      );

      // Wave at water surface
      if (waterH > 12) _drawWave(canvas, w, waterTop, fillColor);

      canvas.restore();

      // Shimmer highlight
      final shimmer = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0.18),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, waterTop, w * 0.35, waterH));
      canvas.save();
      canvas.clipRRect(tankRect);
      canvas.drawRect(Rect.fromLTWH(0, waterTop, w * 0.35, waterH), shimmer);
      canvas.restore();
    }

    // ── Level step markers ────────────────────────────────────────
    for (final step in levelMarkers) {
      if (step <= 0 || step >= 100) continue;
      final y = h - (h * step / 100);
      // Tick on the right wall
      canvas.drawLine(
        Offset(w * 0.68, y), Offset(w - 4, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.65)
          ..strokeWidth = 1.5,
      );
      // Label
      final span = TextSpan(
        text: '$step%',
        style: TextStyle(
          fontSize: 8.0,
          color: Colors.white.withValues(alpha: 0.80),
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(w * 0.68, y - tp.height - 1));
    }

    // ── Motor threshold markers ───────────────────────────────────
    if (motorOnPercent != null && motorOnPercent! > 0 && motorOnPercent! < 100) {
      _drawThresholdMarker(canvas, w, h, motorOnPercent!,
          const Color(0xFFEF4444), '▼');
    }
    if (motorOffPercent != null && motorOffPercent! > 0 && motorOffPercent! <= 100) {
      _drawThresholdMarker(canvas, w, h, motorOffPercent!,
          const Color(0xFF22C55E), '▲');
    }

    // ── Tank wall border ──────────────────────────────────────────
    canvas.drawRRect(
      tankRect,
      Paint()
        ..color = AppColors.primary.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // ── Lid / top cap ─────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.1, 0, w * 0.8, 7),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      Paint()..color = AppColors.primary.withValues(alpha: 0.15),
    );

    // ── Bottom drain ──────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.3, h - 6, w * 0.4, 6),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      ),
      Paint()..color = AppColors.primary.withValues(alpha: 0.15),
    );
  }

  void _drawWave(Canvas canvas, double w, double waterTop, Color color) {
    final path = Path();
    const waveHeight = 7.0;
    const waveCount  = 2.5;

    path.moveTo(0, waterTop + waveHeight);
    for (double x = 0; x <= w; x++) {
      final y = waterTop +
          waveHeight * math.sin(
            (x / w) * waveCount * 2 * math.pi + wavePhase);
      path.lineTo(x, y);
    }
    path.lineTo(w, waterTop + waveHeight + 20);
    path.lineTo(0, waterTop + waveHeight + 20);
    path.close();
    canvas.drawPath(path,
        Paint()..color = color.withValues(alpha: 0.90)..style = PaintingStyle.fill);
  }

  void _drawThresholdMarker(Canvas canvas, double w, double h,
      int percent, Color color, String arrow) {
    final y = h - (h * percent / 100);
    // Left arrow on the left wall
    final arrowPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    final path = Path();
    if (arrow == '▼') {
      path.moveTo(4, y - 7);
      path.lineTo(14, y - 7);
      path.lineTo(9, y);
      path.close();
    } else {
      path.moveTo(4, y + 7);
      path.lineTo(14, y + 7);
      path.lineTo(9, y);
      path.close();
    }
    canvas.drawPath(path, arrowPaint);

    // Dashed line
    final dashPaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    double x = 16;
    while (x < w * 0.65) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), dashPaint);
      x += 8;
    }
  }

  @override
  bool shouldRepaint(TankLevelPainter old) =>
      old.levelPercent    != levelPercent  ||
      old.animValue       != animValue     ||
      old.wavePhase       != wavePhase     ||
      old.isValid         != isValid       ||
      old.motorOnPercent  != motorOnPercent ||
      old.motorOffPercent != motorOffPercent;
}
