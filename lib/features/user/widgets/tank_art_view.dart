import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Designed tank (Canva layers) + live water drawn in code.
//
// Layer order (bottom → top):
//   tank_back.png → live water → tank_front.png → pipe.png → pipe flow +
//   stream (code) → lid_sensor_dry / lid_sensor_wet.png → ticks, motor
//   markers, level text, sensor label (code)
//
// All coordinates below are in the 1080 × 678 artboard of the design files
// (see assets/tank/ and the layout.json that came with them).
// ─────────────────────────────────────────────────────────────────────────────

const double _aw = 1080, _ah = 678;

// Water window (inside of the tank body)
const double _wl = 75, _wt = 232, _wr = 1059, _wb = 639.5;
const double _ww = _wr - _wl;
const double _wh = _wb - _wt;
const double _cx = (_wl + _wr) / 2;
const double _bottomRy = 32.5; // curved bottom of the tank

const Offset _spout = Offset(366.2, 168);
const Offset _led   = Offset(280, 166);

const Color _waterBlue = Color(0xFF4FC3F7);
const Color _ledOn     = Color(0xFF2EE66B);

Path _waterClip() => Path()
  ..moveTo(_wl, _wt)
  ..lineTo(_wr, _wt)
  ..lineTo(_wr, _wb)
  ..arcTo(
      Rect.fromCenter(
          center: const Offset(_cx, _wb), width: _ww, height: _bottomRy * 2),
      0, math.pi, false)
  ..close();

Path _pipePath() => Path()
  ..moveTo(36, 642)
  ..lineTo(36, 78)
  ..quadraticBezierTo(36, 62, 52, 62)
  ..lineTo(350.2, 62)
  ..quadraticBezierTo(366.2, 62, 366.2, 78)
  ..lineTo(366.2, 160);

/// Tank with the designed look. Same inputs as the old painter.
class TankArtView extends StatelessWidget {
  const TankArtView({
    super.key,
    required this.levelPercent,
    required this.isValid,
    required this.inletFlowing,
    this.animValue       = 1.0,
    this.wavePhase       = 0.0,
    this.flowPhase       = 0.0,
    this.levelMarkers    = const [25, 50, 75],
    this.motorOnPercent,
    this.motorOffPercent,
  });

  final int       levelPercent;
  final bool      isValid;
  final bool      inletFlowing;
  final double    animValue;   // 0 → 1 fill-rise intro
  final double    wavePhase;   // 0 → 2π, 0 = static surface
  final double    flowPhase;   // 0 → 1 looping
  final List<int> levelMarkers;
  final int?      motorOnPercent;
  final int?      motorOffPercent;

  Widget _layer(String file) => Positioned.fill(
        child: Image.asset('assets/tank/$file',
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium),
      );

  @override
  Widget build(BuildContext context) {
    final fraction =
        isValid ? (levelPercent / 100.0).clamp(0.0, 1.0) * animValue : 0.0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AspectRatio(
          aspectRatio: _aw / _ah,
          child: RepaintBoundary(
            child: Stack(fit: StackFit.expand, children: [
              _layer('tank_back.png'),
              Positioned.fill(
                child: CustomPaint(
                  painter: _WaterPainter(
                    level: levelPercent,
                    fraction: fraction,
                    wave: wavePhase,
                    flow: flowPhase,
                    bubbles: inletFlowing,
                  ),
                ),
              ),
              _layer('tank_front.png'),
              _layer('pipe.png'),
              Positioned.fill(
                child: CustomPaint(
                  painter: _FlowPainter(
                    flowing: inletFlowing,
                    flow: flowPhase,
                    fraction: fraction,
                  ),
                ),
              ),
              _layer(inletFlowing ? 'lid_sensor_wet.png' : 'lid_sensor_dry.png'),
              Positioned.fill(
                child: CustomPaint(
                  painter: _OverlayPainter(
                    level: levelPercent,
                    valid: isValid,
                    fraction: fraction,
                    wet: inletFlowing,
                    markers: levelMarkers,
                    motorOn: motorOnPercent,
                    motorOff: motorOffPercent,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Live water ───────────────────────────────────────────────────────────────
class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.level,
    required this.fraction,
    required this.wave,
    required this.flow,
    required this.bubbles,
  });
  final int    level;
  final double fraction;
  final double wave;
  final double flow;
  final bool   bubbles;

  @override
  void paint(Canvas canvas, Size size) {
    if (fraction <= 0) return;
    canvas.scale(size.width / _aw, size.height / _ah);

    final top    = _wb - _wh * fraction;
    final bottom = _wb + _bottomRy + 4;
    final color  = AppColors.forLevel(level);

    canvas.save();
    canvas.clipPath(_waterClip());

    canvas.drawRect(Rect.fromLTRB(_wl, top + 14, _wr, bottom),
        Paint()..color = color.withValues(alpha: 0.85));

    // surface wave
    if (_wh * fraction > 40) {
      const amp = 14.0;
      final p = Path()..moveTo(_wl, top + amp);
      for (double x = 0; x <= _ww; x += 4) {
        p.lineTo(_wl + x,
            top + amp * math.sin((x / _ww) * 2.5 * 2 * math.pi + wave));
      }
      p
        ..lineTo(_wr, top + amp + 80)
        ..lineTo(_wl, top + amp + 80)
        ..close();
      canvas.drawPath(p, Paint()..color = color.withValues(alpha: 0.90));
    }

    // depth: lighter at the surface, deeper below
    final depth = Rect.fromLTRB(_wl, top - 14, _wr, bottom);
    canvas.drawRect(
        depth,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.18),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.18),
            ],
          ).createShader(depth));

    // rising bubbles while water is entering
    final span = _wb - top;
    if (bubbles && span > 40) {
      for (var i = 0; i < 7; i++) {
        final x = _wl + _ww * (0.12 + 0.125 * i) + 9 * math.sin(i * 2.3);
        final t = (flow + i * 0.37) % 1.0;
        final y = _wb - 12 - t * (span - 24);
        canvas.drawCircle(
            Offset(x, y),
            3.6 + (i % 3) * 2.1,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.35 * (1 - t * 0.5)));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WaterPainter o) => true;
}

// ── Pipe flow + stream from the spout to the water surface ──────────────────
class _FlowPainter extends CustomPainter {
  _FlowPainter({
    required this.flowing,
    required this.flow,
    required this.fraction,
  });
  final bool   flowing;
  final double flow;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    if (!flowing) return;
    canvas.scale(size.width / _aw, size.height / _ah);

    // water inside the pipe + moving highlights (bottom → spout)
    final pipe = _pipePath();
    canvas.drawPath(
        pipe,
        Paint()
          ..color = _waterBlue.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round);
    const period = 90.0, dash = 26.0;
    final hi = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final m in pipe.computeMetrics()) {
      for (double d = flow * period - period; d < m.length; d += period) {
        final s = d.clamp(0.0, m.length).toDouble();
        final e = (d + dash).clamp(0.0, m.length).toDouble();
        if (e > s) canvas.drawPath(m.extractPath(s, e), hi);
      }
    }

    // stream: spout tip → water surface (or tank floor when empty)
    final surfaceY = fraction > 0 ? _wb - _wh * fraction : _wb;
    final len = surfaceY - _spout.dy;
    if (len <= 4) return;
    final sx = _spout.dx;
    final stream = Path()
      ..moveTo(sx, _spout.dy)
      ..cubicTo(sx + 2, _spout.dy + len * 0.33,
          sx - 2, _spout.dy + len * 0.66, sx, surfaceY);
    final pulse = math.sin(flow * 2 * math.pi);
    canvas.drawPath(
        stream,
        Paint()
          ..color = _waterBlue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 + pulse
          ..strokeCap = StrokeCap.round);
    canvas.drawPath(
        stream.shift(const Offset(-1, 0)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round);

    // splash at the surface
    canvas.drawOval(Rect.fromCenter(center: Offset(sx, surfaceY), width: 44, height: 10),
        Paint()
          ..color = _waterBlue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawOval(Rect.fromCenter(center: Offset(sx, surfaceY), width: 24, height: 6),
        Paint()..color = _waterBlue.withValues(alpha: 0.55));
    const drops = [(-20.0, -9.0, 3.0), (-12.0, -15.0, 2.5), (12.0, -14.0, 2.5),
                   (21.0, -8.0, 3.0), (0.0, -18.0, 2.0)];
    for (var i = 0; i < drops.length; i++) {
      final dy = 3 * math.sin(flow * 2 * math.pi + i);
      canvas.drawCircle(
          Offset(sx + drops[i].$1, surfaceY + drops[i].$2 + dy),
          drops[i].$3,
          Paint()..color = _waterBlue);
    }
  }

  @override
  bool shouldRepaint(_FlowPainter o) => true;
}

// ── Ticks, motor markers, level text, sensor label ──────────────────────────
class _OverlayPainter extends CustomPainter {
  _OverlayPainter({
    required this.level,
    required this.valid,
    required this.fraction,
    required this.wet,
    required this.markers,
    required this.motorOn,
    required this.motorOff,
  });
  final int       level;
  final bool      valid;
  final double    fraction;
  final bool      wet;
  final List<int> markers;
  final int?      motorOn;
  final int?      motorOff;

  double _y(int pct) => _wt + _wh * (1.0 - pct / 100.0);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _aw, size.height / _ah);

    // level step ticks on the right wall: y = top + height * (1 - step/100)
    for (final step in markers) {
      if (step <= 0 || step >= 100) continue;
      final y = _y(step);
      canvas.drawLine(Offset(_wl + _ww * 0.60, y), Offset(_wr - 14, y),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.60)
            ..strokeWidth = 4);
      final tp = TextPainter(
        text: TextSpan(
            text: '$step%',
            style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.80))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(_wl + _ww * 0.60, y - tp.height - 4));
    }

    // motor thresholds (Auto mode)
    if (motorOn != null && motorOn! > 0 && motorOn! < 100) {
      _marker(canvas, motorOn!, const Color(0xFFEF4444), true);
    }
    if (motorOff != null && motorOff! > 0 && motorOff! <= 100) {
      _marker(canvas, motorOff!, const Color(0xFF22C55E), false);
    }

    // level text inside the water
    if (valid && _wh * fraction > 70) {
      final text = TextPainter(
        text: TextSpan(
            text: '$level%',
            style: const TextStyle(
                fontSize: 76,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -2,
                shadows: [Shadow(color: Colors.black45, blurRadius: 14)])),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas,
          Offset(_cx - text.width / 2, _wt + _wh * 0.38 - text.height / 2));
    }

    _label(canvas);
  }

  void _marker(Canvas canvas, int pct, Color c, bool down) {
    final y = _y(pct);
    const x = _wl + 27.0;
    final tri = Path();
    if (down) {
      tri..moveTo(x - 15, y - 21)..lineTo(x + 15, y - 21)..lineTo(x, y);
    } else {
      tri..moveTo(x - 15, y + 21)..lineTo(x + 15, y + 21)..lineTo(x, y);
    }
    tri.close();
    canvas.drawPath(tri, Paint()..color = c.withValues(alpha: 0.85));
    final dashPaint = Paint()
      ..color = c.withValues(alpha: 0.40)
      ..strokeWidth = 3;
    for (double dx = _wl + 48; dx < _wl + _ww * 0.60; dx += 24) {
      canvas.drawLine(Offset(dx, y), Offset(dx + 12, y), dashPaint);
    }
  }

  /// "Status Sensor (Wet/Dry)" bubble in the free band right of the spout,
  /// with a leader line to the sensor LED.
  void _label(Canvas canvas) {
    final fill = wet ? const Color(0xFF1B7F43) : const Color(0xFF2B3440);
    final edge = wet ? _ledOn : const Color(0xFF6B7888);
    final tp = TextPainter(
      text: TextSpan(
          text: 'Status Sensor (${wet ? 'Wet' : 'Dry'})',
          style: const TextStyle(
              fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(420, 80, tp.width + 40, tp.height + 16),
        const Radius.circular(24));
    final midY = rect.top + rect.height / 2;
    final ledTop = _led.dy - (wet ? 28 : 18);

    final leader = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawPath(
        Path()
          ..moveTo(rect.left, midY)
          ..lineTo(_led.dx, midY)
          ..lineTo(_led.dx, ledTop),
        leader);
    canvas.drawCircle(Offset(_led.dx, ledTop), 5, Paint()..color = edge);

    canvas.drawRRect(rect, Paint()..color = fill);
    canvas.drawRRect(rect, Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    tp.paint(canvas, Offset(rect.left + 20, rect.top + 8));
  }

  @override
  bool shouldRepaint(_OverlayPainter o) => true;
}
