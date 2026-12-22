import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../l10n/l10n.dart';

/// Cylindrical overhead-tank painter — reference style.
/// Draws a round tank with horizontal ribs, oval top cap, handle, and water fill.
/// [levelPercent]    current water level (0–100).
/// [animValue]       drives the fill rise (0.0 → 1.0).
/// [wavePhase]       drives wave oscillation (0.0 → 2π); 0 = static surface.
/// [levelMarkers]    custom level percentages to mark on the tank wall.
/// [motorOnPercent]  draws a red threshold marker (motor-on level).
/// [motorOffPercent] draws a green threshold marker (motor-off level).
/// [showInlet]       draws the feed pipe, top-mounted Status Sensor and the
///                   water stream entering the tank (needs [topReserve] px
///                   of free space above the tank for the sensor label).
/// [inletFlowing]    Status Sensor is wet: water stream + flow animation on.
/// [flowPhase]       0.0 → 1.0 looping value that drives the flow animation.
class TankLevelPainter extends CustomPainter {
  TankLevelPainter({
    required this.levelPercent,
    required this.isValid,
    this.animValue       = 1.0,
    this.wavePhase       = 0.0,
    this.levelMarkers    = const [25, 50, 75],
    this.motorOnPercent,
    this.motorOffPercent,
    this.showInlet    = false,
    this.inletFlowing = false,
    this.flowPhase    = 0.0,
    this.topReserve   = 0.0,
  });

  final int      levelPercent;
  final bool     isValid;
  final double   animValue;
  final double   wavePhase;
  final List<int> levelMarkers;
  final int?     motorOnPercent;
  final int?     motorOffPercent;
  final bool     showInlet;
  final bool     inletFlowing;
  final double   flowPhase;
  final double   topReserve;

  static const double _hPad     = 2.0;
  static const double _outlineW = 2.5;
  static const int    _kRibs    = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final w  = size.width;
    final oy = showInlet ? topReserve : 0.0;   // free band above the tank
    final h  = size.height - oy;

    // ── Measurements ──────────────────────────────────────────
    final capH    = h * 0.065;    // height of top / bottom ellipse cap
    final handleH = h * 0.055;    // handle height above top cap
    final bodyTop = oy + handleH + capH * 0.5;
    final bodyBot = oy + h - capH * 0.5;
    final bodyH   = bodyBot - bodyTop;
    final inset   = showInlet ? 20.0 : 0.0;     // room for the feed pipe
    final bx      = _hPad + inset;
    final bw      = w - _hPad * 2 - inset;
    final bodyRect = Rect.fromLTWH(bx, bodyTop, bw, bodyH);

    // ── 1. Dark body background ───────────────────────────────
    canvas.drawRect(bodyRect,
        Paint()..color = const Color(0xFF0A2535));
    if (showInlet) {
      // cylindrical shading: darker edges, soft highlight on the left third
      canvas.drawRect(bodyRect, Paint()
        ..shader = LinearGradient(colors: [
          Colors.black.withValues(alpha: 0.35),
          Colors.white.withValues(alpha: 0.07),
          Colors.black.withValues(alpha: 0.05),
          Colors.black.withValues(alpha: 0.38),
        ], stops: const [0.0, 0.28, 0.6, 1.0]).createShader(bodyRect));
    }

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
      if (showInlet) {
        // depth gradient: lighter at the surface, deeper below
        canvas.drawRect(
          Rect.fromLTWH(bx, waterTop, bw, waterH + 8),
          Paint()..shader = LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.18),
                     Colors.transparent,
                     Colors.black.withValues(alpha: 0.18)],
          ).createShader(Rect.fromLTWH(bx, waterTop, bw, waterH + 8)));
        if (inletFlowing) _drawBubbles(canvas, bx, bw, waterTop, bodyBot);
      }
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
    final hndX = bx + bw * 0.5 - hndW * 0.5;
    final hp = Path()
      ..moveTo(hndX, bodyTop - capH * 0.5)
      ..lineTo(hndX, handleH * 0.35)
      ..arcToPoint(
        Offset(hndX + hndW, handleH * 0.35),
        radius: Radius.circular(hndW * 0.5),
        clockwise: false,
      )
      ..lineTo(hndX + hndW, bodyTop - capH * 0.5);
    if (!showInlet) {
      canvas.drawPath(
          hp,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.80)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _outlineW
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }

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
          bx + bw * 0.5 - tp.width * 0.5,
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

    // ── 11. Feed pipe, Status Sensor and incoming water ───────
    if (showInlet) {
      _drawInlet(canvas, w, bx, bw, bodyTop, bodyBot, capH, waterTop);
    }
  }

  // ── Inlet: feed pipe + top-mounted Status Sensor + stream ────

  void _drawInlet(Canvas canvas, double w, double bx, double bw,
      double bodyTop, double bodyBot, double capH, double waterTop) {
    const pipeW  = 8.0;
    final pipeX  = _hPad + 7.0;                 // vertical run, left of tank
    final pipeY  = topReserve - 4.0;            // horizontal run above lid
    final outX   = bx + bw * 0.30;              // spout position
    final spoutY = bodyTop - capH * 0.5 + 3;    // spout tip (on the top cap)
    final yBot   = bodyBot + capH * 0.5;
    const r      = 9.0;

    final path = Path()
      ..moveTo(pipeX, yBot)
      ..lineTo(pipeX, pipeY + r)
      ..quadraticBezierTo(pipeX, pipeY, pipeX + r, pipeY)
      ..lineTo(outX - r, pipeY)
      ..quadraticBezierTo(outX, pipeY, outX, pipeY + r)
      ..lineTo(outX, spoutY);

    // pipe body + highlight
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFF7D8B9B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = pipeW
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(path, Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round);
    // pipe flange where it leaves the tank base
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(pipeX, yBot - 2),
                width: pipeW + 5, height: 5),
            const Radius.circular(2)),
        Paint()..color = const Color(0xFF5E6B7A));

    const water = Color(0xFF4FC3F7);
    if (inletFlowing) {
      // water inside the pipe + moving highlights (bottom → spout)
      canvas.drawPath(path, Paint()
        ..color = water.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = pipeW - 3
        ..strokeJoin = StrokeJoin.round);
      for (final m in path.computeMetrics()) {
        const n = 6;
        for (var i = 0; i < n; i++) {
          final d0 = ((flowPhase + i / n) % 1.0) * m.length;
          final d1 = math.min(d0 + 12, m.length);
          canvas.drawPath(m.extractPath(d0, d1), Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round);
        }
      }
      // falling stream: spout → water surface (or tank floor when empty)
      final endY = math.max(waterTop, spoutY + 6);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(outX - 2.6, spoutY, outX + 2.6, endY),
              const Radius.circular(2.5)),
          Paint()..color = water.withValues(alpha: 0.60));
      for (var i = 0; i < 5; i++) {
        final y = spoutY + ((flowPhase * 1.0 + i / 5) % 1.0) * (endY - spoutY);
        canvas.drawCircle(Offset(outX + (i.isEven ? -0.8 : 0.8), y), 1.7,
            Paint()..color = Colors.white.withValues(alpha: 0.9));
      }
      // splash ring + droplets where the stream lands
      final ring = flowPhase;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(outX, endY),
              width: 8 + 22 * ring, height: 3 + 6 * ring),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55 * (1 - ring))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
      for (var i = 0; i < 4; i++) {
        final a = -math.pi * (0.2 + 0.2 * i);
        final d = 4 + 8 * ring;
        canvas.drawCircle(
            Offset(outX + math.cos(a) * d, endY + math.sin(a) * d * 0.9),
            1.2, Paint()..color = Colors.white.withValues(
                alpha: 0.8 * (1 - ring)));
      }
    }

    // ── Lid with Status Sensor on top of the tank ──
    final sx      = bx + bw * 0.68;
    final lidTopY = bodyTop - capH * 0.5 - 7;
    final lid = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(sx, lidTopY + 3.5),
            width: 22, height: 9),
        const Radius.circular(3));
    canvas.drawRRect(lid, Paint()..color = const Color(0xFF0B1B27));
    canvas.drawRRect(lid, Paint()
      ..color = Colors.black.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke..strokeWidth = 1.2);

    final ledC  = Offset(sx, lidTopY - 1);
    final wet   = inletFlowing;
    final ledCol = wet ? const Color(0xFF2EE66B) : const Color(0xFF5E7A6A);
    if (wet) {
      canvas.drawCircle(ledC, 9, Paint()
        ..color = const Color(0xFF2EE66B).withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    canvas.drawOval(Rect.fromCenter(center: ledC, width: 14, height: 7),
        Paint()..color = ledCol);
    canvas.drawOval(
        Rect.fromCenter(center: ledC.translate(-2, -1), width: 5, height: 2),
        Paint()..color = Colors.white.withValues(alpha: 0.5));

    // ── Label bubble: "Status Sensor (Dry / Wet)" ──
    final bubbleFill = wet ? const Color(0xFF1B7F43) : const Color(0xFF2B3440);
    final bubbleEdge = wet ? const Color(0xFF2EE66B) : const Color(0xFF6B7888);
    final tp = TextPainter(
      textAlign: TextAlign.center,
      text: TextSpan(children: [
        TextSpan(text: '${l10nNow.tankArtStatusSensorLabel}\n',
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700,
                color: Colors.white, height: 1.25)),
        TextSpan(text: wet ? l10nNow.tankArtWet : l10nNow.tankArtDry,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                color: Colors.white, height: 1.25)),
      ]),
      textDirection: TextDirection.ltr,
    )..layout();
    final bw2 = tp.width + 18;
    final bh2 = tp.height + 8;
    final bxL = (sx - bw2 / 2).clamp(2.0, w - bw2 - 2.0).toDouble();
    final byT = 1.0;
    final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bxL, byT, bw2, bh2), const Radius.circular(9));
    canvas.drawRRect(rect, Paint()..color = bubbleFill);
    canvas.drawRRect(rect, Paint()
      ..color = bubbleEdge
      ..style = PaintingStyle.stroke..strokeWidth = 1.3);
    tp.paint(canvas, Offset(bxL + 9, byT + 4));
    // pointer from bubble to LED
    canvas.drawLine(Offset(sx, byT + bh2), Offset(sx, ledC.dy - 4),
        Paint()..color = bubbleEdge..strokeWidth = 1.3);
    canvas.drawCircle(Offset(sx, ledC.dy - 4), 1.8, Paint()..color = bubbleEdge);
  }

  void _drawBubbles(Canvas canvas, double bx, double bw,
      double waterTop, double bodyBot) {
    final span = bodyBot - waterTop;
    if (span < 12) return;
    for (var i = 0; i < 7; i++) {
      final x = bx + bw * (0.12 + 0.125 * i) + 3 * math.sin(i * 2.3);
      final t = (flowPhase + i * 0.37) % 1.0;
      final y = bodyBot - 4 - t * (span - 6);
      canvas.drawCircle(Offset(x, y), 1.2 + (i % 3) * 0.7,
          Paint()..color = Colors.white.withValues(alpha: 0.35 * (1 - t * 0.5)));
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
      old.motorOffPercent != motorOffPercent ||
      old.showInlet       != showInlet     ||
      old.inletFlowing    != inletFlowing  ||
      old.flowPhase       != flowPhase     ||
      old.topReserve      != topReserve    ||
      old.levelMarkers    != levelMarkers;
}
