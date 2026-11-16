import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';

/// Cylindrical overhead-tank painter — reference style.
/// Draws a round tank with horizontal ribs, oval top cap, handle, and water fill.
/// [levelPercent]    current water level (0–100).
/// [animValue]       drives the fill rise (0.0 → 1.0).
/// [wavePhase]       drives wave oscillation (0.0 → 2π); 0 = static surface.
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

  static const double _hPad     = 2.0;
  static const double _outlineW = 2.5;
  static const int    _kRibs    = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ── Measurements ──────────────────────────────────────────
    final capH    = h * 0.065;    // height of top / bottom ellipse cap
    final handleH = h * 0.055;    // handle height above top cap
    final bodyTop = handleH + capH * 0.5;
    final bodyBot = h - capH * 0.5;
    final bodyH   = bodyBot - bodyTop;
    final bx      = _hPad;
    final bw      = w - _hPad * 2;
    final bodyRect = Rect.fromLTWH(bx, bodyTop, bw, bodyH);

    // ── 1. Dark body background ───────────────────────────────
    canvas.drawRect(bodyRect,
        Paint()..color = const Color(0xFF0A2535));

    // ── 2. Water fill (clipped to body rect) ─────────────────
    final fillFraction = isValid ? (levelPercent / 100.0) * animValue : 0.0;
    final waterH   = bodyH * fillFraction;
    final waterTop = bodyBot - waterH;
    final fillColor = AppColors.forLevel(levelPercent);

    if (waterH > 0) {
      canvas.save();
      canvas.clipRect(bodyRect);
      canvas.drawRect(
        Rect.fromLTWH(bx, waterTop + 8, bw, waterH),
        Paint()..color = fillColor.withValues(alpha: 0.85),
      );
      if (waterH > 14) _drawWave(canvas, bx, bw, waterTop, fillColor);
      canvas.restore();
    }

    // ── 3. Horizontal ribs (oval rings) ──────────────────────
    final ribPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (int i = 1; i <= _kRibs; i++) {
      final ribY = bodyTop + bodyH * i / (_kRibs + 1);
      canvas.drawOval(
          Rect.fromLTWH(bx, ribY - capH * 0.28, bw, capH * 0.56),
          ribPaint);
    }

    // ── 4. Level step markers (ticks on right wall) ──────────
    for (final step in levelMarkers) {
      if (step <= 0 || step >= 100) continue;
      final y = bodyTop + bodyH * (1.0 - step / 100.0);
      canvas.drawLine(
        Offset(bx + bw * 0.60, y), Offset(bx + bw - 4, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.60)
          ..strokeWidth = 1.2,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '$step%',
          style: TextStyle(
            fontSize: 7.5, fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.75)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(bx + bw * 0.60, y - tp.height - 1));
    }

    // ── 5. Body outline ───────────────────────────────────────
    canvas.drawRect(bodyRect,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _outlineW);

    // ── 6. Bottom cap ellipse ─────────────────────────────────
    _drawCapEllipse(canvas,
        Rect.fromLTWH(bx, bodyBot - capH * 0.5, bw, capH),
        const Color(0xFF082030));

    // ── 7. Top cap ellipse (slightly wider than body) ─────────
    _drawCapEllipse(canvas,
        Rect.fromLTWH(bx - 3, bodyTop - capH * 0.5, bw + 6, capH),
        const Color(0xFF133248));

    // ── 8. Handle (inverted U arch above top cap) ─────────────
    final hndW = bw * 0.22;
    final hndX = w * 0.5 - hndW * 0.5;
    final hp = Path()
      ..moveTo(hndX, bodyTop - capH * 0.5)
      ..lineTo(hndX, handleH * 0.35)
      ..arcToPoint(
        Offset(hndX + hndW, handleH * 0.35),
        radius: Radius.circular(hndW * 0.5),
        clockwise: false,
      )
      ..lineTo(hndX + hndW, bodyTop - capH * 0.5);
    canvas.drawPath(
        hp,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _outlineW
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);

    // ── 9. Level text inside the tank ─────────────────────────
    if (isValid && waterH > 24) {
      final fs = math.min(bw * 0.18, 24.0);
      final tp = TextPainter(
        text: TextSpan(
          text: '$levelPercent%',
          style: TextStyle(
            fontSize: fs,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black45, blurRadius: 5)],
            letterSpacing: -1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(
          w * 0.5 - tp.width * 0.5,
          bodyTop + bodyH * 0.38 - tp.height * 0.5));
    }

    // ── 10. Motor threshold markers ───────────────────────────
    if (motorOnPercent != null && motorOnPercent! > 0 && motorOnPercent! < 100) {
      _drawThresholdMarker(canvas, bx, bw, bodyTop, bodyH,
          motorOnPercent!, const Color(0xFFEF4444), true);
    }
    if (motorOffPercent != null && motorOffPercent! > 0 && motorOffPercent! <= 100) {
      _drawThresholdMarker(canvas, bx, bw, bodyTop, bodyH,
          motorOffPercent!, const Color(0xFF22C55E), false);
    }
  }

  // ── Helpers ──────────────────────────────────────────────────

  void _drawCapEllipse(Canvas canvas, Rect rect, Color fill) {
    canvas.drawOval(rect, Paint()..color = fill);
    canvas.drawOval(
        rect,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _outlineW);
  }

  void _drawWave(Canvas canvas, double bx, double bw,
      double waterTop, Color color) {
    final path = Path();
    const wh = 7.0;
    path.moveTo(bx, waterTop + wh);
    for (double x = 0; x <= bw; x++) {
      final y = waterTop + wh *
          math.sin((x / bw) * 2.5 * 2 * math.pi + wavePhase);
      path.lineTo(bx + x, y);
    }
    path.lineTo(bx + bw, waterTop + wh + 24);
    path.lineTo(bx,       waterTop + wh + 24);
    path.close();
    canvas.drawPath(path,
        Paint()..color = color.withValues(alpha: 0.90));
  }

  void _drawThresholdMarker(Canvas canvas, double bx, double bw,
      double bodyTop, double bodyH, int percent, Color color, bool isDown) {
    final y = bodyTop + bodyH * (1.0 - percent / 100.0);
    final arrowPath = Path();
    if (isDown) {
      arrowPath
        ..moveTo(bx + 3, y - 7)
        ..lineTo(bx + 13, y - 7)
        ..lineTo(bx + 8, y);
    } else {
      arrowPath
        ..moveTo(bx + 3, y + 7)
        ..lineTo(bx + 13, y + 7)
        ..lineTo(bx + 8, y);
    }
    arrowPath.close();
    canvas.drawPath(arrowPath,
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..style = PaintingStyle.fill);
    // Dashed threshold line
    final dashPaint = Paint()
      ..color = color.withValues(alpha: 0.40)
      ..strokeWidth = 1.0;
    double x = bx + 16;
    while (x < bx + bw * 0.60) {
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
