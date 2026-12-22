import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../models/level_stage.dart';
import 'flow_art.dart';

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
    this.showTicks = true,
    this.showPipe = true,        // feed pipe + stream (OHT only)
    this.showLid = true,         // status-sensor lid + label (OHT only)
    this.levelFontSize = 76,
    this.levelColor,
    this.borderWidth = 6,
  });

  final double    borderWidth;  // tank outline, in artboard units
  final Color?    levelColor;   // stage colour; falls back to the % colour
  final bool      showPipe;
  final bool      showLid;
  final double    levelFontSize;
  final bool      showTicks;   // false when a side ruler shows the steps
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
                    color: levelColor ?? AppColors.forLevel(levelPercent),
                  ),
                ),
              ),
              _layer('tank_front.png'),
              // Clear outline around the tank body (the artwork's own line is
              // only a hairline).
              Positioned.fill(
                child: CustomPaint(
                  painter: _BorderPainter(
                    width: borderWidth,
                    color: AppColors.dark
                        ? const Color(0xFF8FD0F5)
                        : const Color(0xFF1976D2),
                  ),
                ),
              ),
              if (showPipe) ...[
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
              ],
              if (showLid)
                _layer(inletFlowing
                    ? 'lid_sensor_wet.png' : 'lid_sensor_dry.png'),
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
                    showTicks: showTicks,
                    showLabel: showLid,
                    levelFontSize: levelFontSize,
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

// ── Tank outline ─────────────────────────────────────────────────────────────
class _BorderPainter extends CustomPainter {
  _BorderPainter({required this.width, required this.color});
  final double width;
  final Color  color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _aw, size.height / _ah);
    // left side, curved bottom, right side (the lid already has its own edge)
    // The artwork's own edge is dark navy, so the outline sits just OUTSIDE
    // it (half a stroke out) and uses a contrasting colour.
    final o = width / 2 + 2;
    final path = Path()
      ..moveTo(_wl - o, 222)
      ..lineTo(_wl - o, _wb)
      ..arcTo(
          Rect.fromCenter(
              center: const Offset(_cx, _wb),
              width: _ww + o * 2, height: _bottomRy * 2 + o * 2),
          math.pi, -math.pi, false)
      ..lineTo(_wr + o, 222);
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_BorderPainter o) => o.width != width || o.color != color;
}

// ── Live water ───────────────────────────────────────────────────────────────
class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.level,
    required this.fraction,
    required this.wave,
    required this.flow,
    required this.bubbles,
    required this.color,
  });
  final Color  color;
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
    canvas.save();
    canvas.clipPath(_waterClip());

    // plain, flat water level (no waves)
    canvas.drawRect(Rect.fromLTRB(_wl, top, _wr, bottom),
        Paint()..color = color.withValues(alpha: 0.88));
    canvas.drawLine(Offset(_wl, top + 1.5), Offset(_wr, top + 1.5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = 3);

    // depth: lighter at the surface, deeper below
    final depth = Rect.fromLTRB(_wl, top, _wr, bottom);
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
    this.showTicks = true,
    this.showLabel = true,
    this.levelFontSize = 76,
  });
  final bool      showLabel;
  final double    levelFontSize;
  final bool      showTicks;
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
    for (final step in showTicks ? markers : const <int>[]) {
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
            style: TextStyle(
                fontSize: levelFontSize,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -2,
                shadows: [Shadow(color: Colors.black45, blurRadius: 14)])),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas,
          Offset(_cx - text.width / 2, _wt + _wh * 0.38 - text.height / 2));
    }

    if (showLabel) _label(canvas);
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


// ═════════════════════════════════════════════════════════════════════════════
// WATER SYSTEM SCENE
//
//   source → pipe → motor → pipe ┐
//                                └→ tank feed pipe → spout
//
// One continuous animated pipe: it comes down from the tank's feed pipe, runs
// along the bottom and drops into the motor, centred below the tank. Labels
// sit left (motor) and right (source). A level ruler stands beside the tank.
//
// Source variants:
//   • illustrated source (open well, river, …): motor + source stacked, joined
//     by a short pipe.
//   • borewell: the pump is submersible, so there is no separate motor image
//     or pipe: the pipe goes straight into the borewell.
//   • UG tank with level monitoring: a small tank with a live water level and
//     its own 3-step ruler; the motor's suction pipe dips into it.
//
// All positions are artboard units, scaled to the available width.
// ═════════════════════════════════════════════════════════════════════════════
const double _lx   = 124;                    // left lane for the feed pipe
const double _gut  = 150;                    // right gutter for the ruler
const double _sceneW = _lx + _aw + _gut;
const double _pipeX  = _lx + 35.5;           // centre of the tank's feed pipe
const double _pipeW  = 26;                   // width of that pipe in the art
const double _cxs    = _sceneW / 2;          // centre line of motor / source
const double _motorU = 310;                  // motor image width
const double _srcU   = 290;                  // source image width
const double _imgBand = 80 / 1024;           // transparent band in the art
const double _stubW  = _motorU * 43 / 1024;  // pipe stub of the artwork
const double _motorH = _motorU * (1 - 2 * _imgBand);
const double _srcH   = _srcU * (1 - _imgBand);
const double _flangeBottom = 650;            // base of the tank's feed pipe
const double _tankBottom   = 673;            // lowest point of the OHT body
const double _runY     = _tankBottom + 27;   // horizontal run, clear of tank
const double _redTop   = _runY + 26;         // reducer: pipe → motor stub
const double _redBot   = _redTop + 24;
const double _motorTop = _redBot + 36;
const double _motorBottom = _motorTop + _motorH;
const double _ruler1X  = 1090;               // ruler x in tank art units

// UG tank drawn with the OHT artwork, smaller, without feed pipe / lid.
// Its size follows its capacity against the roof tank (see _UgGeom).
const double _ugArtTop = 170;                // art y where the tank body starts
const double _ugArtBottom = 673;
const double _ugBodyY = _motorBottom + 64;   // scene y of the UG body top

class _UgGeom {
  _UgGeom(double ratio)
      : k = (_ugK0 * ratio.clamp(0.7, 1.35)).toDouble();
  static const double _ugK0 = 520 / _aw;     // size when both tanks match

  /// Size from litres: area follows litres, so the side scales with the root.
  factory _UgGeom.fromLitres(int ohtL, int ugL) {
    if (ohtL <= 0 || ugL <= 0) return _UgGeom(1.0);
    return _UgGeom(math.sqrt(ugL / ohtL));
  }

  final double k;                            // art → scene scale
  double get w => _aw * k;
  double get bodyH => (_ugArtBottom - _ugArtTop) * k;
  double get boxTop => _ugBodyY - _ugArtTop * k;
  double get left => _cxs - w / 2;
  double y(double artY) => boxTop + artY * k;
}


// ═════════════════════════════════════════════════════════════════════════════
//  UG cross-section scene
//  Ground line, UG tank in a concrete pit below it, motor on a pad at ground
//  level and the roof tank high on a steel tower. The UG pit grows with its
//  litres against the roof tank. Units: scene units, 1060 wide.
// ═════════════════════════════════════════════════════════════════════════════
const double _xW      = 1060;
const double _xOw     = 340;               // roof tank width
const double _xOx     = 640;               // roof tank left
const double _xOy     = 8;                 // roof tank art box top
const double _xTowerH = 160;
const double _xMs     = 150;               // motor image size
const double _xCx     = 505;               // motor centre line
const double _xPitX   = 18;
const double _xWall   = 14;

class _UgSection extends StatelessWidget {
  const _UgSection(this.p);
  final WaterSystemScene p;

  @override
  Widget build(BuildContext context) {
    const k = _xOw / _aw;
    const bodyBottom = _xOy + 673 * k;
    const gy = bodyBottom + _xTowerH;
    final ratio = (p.ohtCapacityLitres > 0 && p.ugCapacityLitres > 0)
        ? math.sqrt(p.ugCapacityLitres / p.ohtCapacityLitres) : 1.0;
    final uw = 330.0 * ratio.clamp(0.8, 1.8).toDouble();
    final uh = uw * 0.38;
    const pitTop = gy + 10;
    final sceneH = pitTop + uh + 28;
    const motorH = _xMs * (1 - 2 * _imgBand);
    const padTop = gy - 12;
    const motorTop = padTop - motorH;

    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth, 640.0);
      final s = w / _xW;
      double frac(bool ok, int pct) =>
          ok ? (pct / 100.0).clamp(0.0, 1.0) * p.animValue : 0.0;

      return Center(
        child: SizedBox(
          width: w, height: sceneH * s,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SectionBackPainter(
                  s: s, gy: gy, pitTop: pitTop, uw: uw, uh: uh,
                  sceneH: sceneH,
                  ugLevels: p.ugLevels, ugLevel: p.ugLevel,
                  ugValid: p.ugValid,
                  ugFraction: frac(p.ugValid, p.ugLevel),
                  ugColor: p.ugColor ?? _waterBlue,
                ),
              ),
            ),
            Positioned(
              left: _xOx * s, top: _xOy * s,
              width: _aw * k * s, height: _ah * k * s,
              child: TankArtView(
                levelPercent:    p.levelPercent,
                isValid:         p.isValid,
                inletFlowing:    p.inletFlowing,
                animValue:       p.animValue,
                wavePhase:       p.wavePhase,
                flowPhase:       p.flowPhase,
                levelMarkers:    const [],
                motorOnPercent:  p.motorOnPercent,
                motorOffPercent: p.motorOffPercent,
                showTicks:       false,
                levelColor:      p.levelColor,
                levelFontSize:   150,
                borderWidth:     7 / k,
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _SectionPipePainter(
                  s: s, gy: gy, uw: uw, uh: uh, pitTop: pitTop,
                  motorTop: motorTop, padTop: padTop,
                  flowing: p.inletFlowing, flow: p.flowPhase,
                ),
              ),
            ),
            Positioned(
              left: (_xCx - _xMs / 2) * s, top: motorTop * s,
              child: MotorArt(
                  motorState: p.motorState,
                  confirmedRunning: p.confirmedRunning,
                  size: _xMs * s),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RulerPainter(
                  s: s, ox: _xOx, oy: _xOy, k: k, rx: _ruler1X,
                  levels: p.levels,
                  level: p.levelPercent,
                  valid: p.isValid,
                  fraction: frac(p.isValid, p.levelPercent),
                ),
              ),
            ),
            // UG info in the sky above the pit
            Positioned(
              left: 10 * s, top: 6 * s, width: 400 * s,
              child: Align(
                  alignment: Alignment.topLeft, child: p.sourceInfo),
            ),
            // motor label, left of the motor
            Positioned(
              left: 0, width: (_xCx - _xMs / 2 - 8) * s,
              top: motorTop * s, height: motorH * s,
              child: Align(
                  alignment: Alignment.centerRight, child: p.motorInfo),
            ),
          ]),
        ),
      );
    });
  }
}

class _SectionBackPainter extends CustomPainter {
  _SectionBackPainter({
    required this.s,
    required this.gy,
    required this.pitTop,
    required this.uw,
    required this.uh,
    required this.sceneH,
    required this.ugLevels,
    required this.ugLevel,
    required this.ugValid,
    required this.ugFraction,
    required this.ugColor,
  });
  final double s, gy, pitTop, uw, uh, sceneH, ugFraction;
  final List<int> ugLevels;
  final int  ugLevel;
  final bool ugValid;
  final Color ugColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    final dark = AppColors.dark;
    const k = _xOw / _aw;

    // sky + soil
    canvas.drawRect(
        Rect.fromLTWH(0, 0, _xW, gy),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0xFF0F2233), Color(0xFF1A3A52)]
                : const [Color(0xFFCDE9FA), Color(0xFFF1F8FD)],
          ).createShader(Rect.fromLTWH(0, 0, _xW, gy)));
    canvas.drawRect(Rect.fromLTWH(0, gy, _xW, sceneH - gy),
        Paint()..color = dark ? const Color(0xFF3A2E25) : const Color(0xFFB59473));
    // soil specks (fixed pattern)
    var seed = 7;
    final speck = Paint()
      ..color = (dark ? Colors.black : const Color(0xFF6E5238))
          .withValues(alpha: 0.28);
    for (var i = 0; i < 150; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final x = (seed % 1060).toDouble();
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final y = gy + 14 + (seed % (sceneH - gy - 16).round()).toDouble();
      canvas.drawCircle(Offset(x, y), 2.2, speck);
    }
    // grass strip
    canvas.drawRect(Rect.fromLTWH(0, gy - 4, _xW, 8),
        Paint()..color = const Color(0xFF5E9B4A));

    // steel tower under the roof tank
    final steel = Paint()
      ..color = dark ? const Color(0xFF8FA3B5) : const Color(0xFF55657A)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.square;
    final beamY = _xOy + 673 * k + 2;
    final lx = _xOx + _xOw * 0.20, rx = _xOx + _xOw * 0.80;
    canvas.drawLine(Offset(lx, beamY), Offset(lx, gy), steel);
    canvas.drawLine(Offset(rx, beamY), Offset(rx, gy), steel);
    final brace = Paint()
      ..color = steel.color
      ..strokeWidth = 4;
    final midY = beamY + (gy - beamY) * 0.5;
    canvas.drawLine(Offset(lx, beamY + 8), Offset(rx, midY), brace);
    canvas.drawLine(Offset(rx, beamY + 8), Offset(lx, midY), brace);
    canvas.drawLine(Offset(lx, midY), Offset(rx, gy - 4), brace);
    canvas.drawLine(Offset(rx, midY), Offset(lx, gy - 4), brace);
    canvas.drawLine(Offset(lx, midY), Offset(rx, midY), brace);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(_xOx - 8, beamY - 2, _xOw + 16, 10),
            const Radius.circular(3)),
        Paint()..color = dark ? const Color(0xFFA9BBCB) : const Color(0xFF3F4D5F));

    // concrete pad under the motor
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(_xCx - _xMs * 0.46, gy - 12, _xMs * 0.92, 12),
            const Radius.circular(2)),
        Paint()..color = dark ? const Color(0xFF7A8794) : const Color(0xFFC9CDD2));

    // UG pit
    final concrete = dark ? const Color(0xFF6B7783) : const Color(0xFFBFC4CA);
    final outer = Rect.fromLTWH(_xPitX, pitTop, uw, uh);
    canvas.drawRRect(RRect.fromRectAndRadius(outer, const Radius.circular(4)),
        Paint()..color = concrete);
    final cav = Rect.fromLTRB(_xPitX + _xWall, pitTop + _xWall,
        _xPitX + uw - _xWall, pitTop + uh - _xWall);
    canvas.drawRect(cav,
        Paint()..color = dark ? const Color(0xFF1B2833) : const Color(0xFF3A4A58));
    final wTop = cav.bottom - cav.height * ugFraction;
    if (ugFraction > 0) {
      canvas.drawRect(Rect.fromLTRB(cav.left, wTop, cav.right, cav.bottom),
          Paint()..color = ugColor.withValues(alpha: 0.88));
      canvas.drawLine(Offset(cav.left, wTop + 1.5), Offset(cav.right, wTop + 1.5),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..strokeWidth = 3);
    }
    // outline just outside the pit
    canvas.drawRRect(
        RRect.fromRectAndRadius(outer.inflate(2), const Radius.circular(5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = dark ? const Color(0xFF8FD0F5) : const Color(0xFF1976D2));

    // float steps on the inner left wall
    final u = 1 / s;
    for (final pct in ugLevels) {
      if (pct <= 0 || pct > 100) continue;
      final y = cav.bottom - cav.height * pct / 100;
      final reached = ugValid && ugLevel >= pct;
      canvas.drawLine(Offset(cav.left, y), Offset(cav.left + 16 * u, y),
          Paint()
            ..color = reached ? Colors.white : Colors.white54
            ..strokeWidth = 2 * u);
      final tp = TextPainter(
        text: TextSpan(
            text: '$pct%',
            style: TextStyle(
                fontSize: 9.5 * u,
                fontWeight: reached ? FontWeight.w800 : FontWeight.w600,
                color: Colors.white.withValues(alpha: reached ? 1 : 0.75))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cav.left + 20 * u, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_SectionBackPainter o) => true;
}

class _SectionPipePainter extends CustomPainter {
  _SectionPipePainter({
    required this.s,
    required this.gy,
    required this.uw,
    required this.uh,
    required this.pitTop,
    required this.motorTop,
    required this.padTop,
    required this.flowing,
    required this.flow,
  });
  final double s, gy, uw, uh, pitTop, motorTop, padTop, flow;
  final bool flowing;

  void _pipe(Canvas canvas, Path path, double w) {
    canvas.drawPath(path, _stroke(w + 4, _pipeEdge));
    canvas.drawPath(path, _stroke(w, _pipeBody));
    if (!flowing) {
      canvas.drawPath(path,
          _stroke(w * 0.16, Colors.white.withValues(alpha: 0.55)));
      return;
    }
    canvas.drawPath(path,
        _stroke(w * 0.55, _waterBlue.withValues(alpha: 0.95)));
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final len = m.length;
    final dash = _stroke(w * 0.14, Colors.white.withValues(alpha: 0.85))
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final t = (flow + i / 4.0) % 1.0;
      final a = t * len;
      final b = math.min(a + len * 0.05, len);
      if (b > a) canvas.drawPath(m.extractPath(a, b), dash);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    const k = _xOw / _aw;
    const pipeX = _xOx + 35.5 * k;           // the roof tank's own feed pipe
    const flangeY = _xOy + 650 * k;
    final yu = motorTop - 34;

    // suction: UG → motor (buried)
    final dipX = _xPitX + uw - 44;
    final dipEnd = pitTop + uh - _xWall - 16;
    final pts = <Offset>[Offset(dipX, dipEnd), Offset(dipX, gy + 8)];
    if ((dipX - _xCx).abs() > 1) pts.add(const Offset(_xCx, gy + 8));
    pts.add(Offset(_xCx, padTop - 4));
    _pipe(canvas, _poly(pts, 10), 12);

    // discharge: motor → roof tank
    final up = _poly([
      Offset(_xCx, motorTop + 6),
      Offset(_xCx, yu),
      Offset(pipeX, yu),
      const Offset(pipeX, flangeY),
    ], 12);
    _pipe(canvas, up, 12);
  }

  @override
  bool shouldRepaint(_SectionPipePainter o) => true;
}

class WaterSystemScene extends StatelessWidget {
  const WaterSystemScene({
    super.key,
    required this.levelPercent,
    required this.isValid,
    required this.inletFlowing,
    required this.levels,
    required this.motorState,
    required this.confirmedRunning,
    required this.sourceType,
    required this.motorInfo,
    required this.sourceInfo,
    this.ugEnabled = false,
    this.ugLevel = 0,
    this.ugValid = false,
    this.ugLevels = const [20, 50, 100],
    this.levelColor,
    this.ugColor,
    this.animValue = 1.0,
    this.wavePhase = 0.0,
    this.flowPhase = 0.0,
    this.motorOnPercent,
    this.motorOffPercent,
    this.ohtCapacityLitres = 0,
    this.ugCapacityLitres = 0,
  });

  final int       ohtCapacityLitres; // sizes the UG tank against the OHT
  final int       ugCapacityLitres;
  final int       levelPercent;
  final bool      isValid;
  final bool      inletFlowing;
  final List<int> levels;            // configured steps, last = 100
  final String    motorState;
  final bool      confirmedRunning;
  final String    sourceType;
  final Widget    motorInfo;         // label left of the motor
  final Widget    sourceInfo;        // label beside the source / UG tank
  final bool      ugEnabled;         // UG level monitoring on
  final int       ugLevel;
  final bool      ugValid;
  final List<int> ugLevels;          // UG float steps (3 floats)
  final Color?    levelColor;        // OHT water colour (stage based)
  final Color?    ugColor;           // UG water colour (stage based)
  final double    animValue;
  final double    wavePhase;
  final double    flowPhase;
  final int?      motorOnPercent;
  final int?      motorOffPercent;

  @override
  Widget build(BuildContext context) {
    if (sourceType == 'ug_tank' && ugEnabled) return _UgSection(this);
    final pumpInside = sourceType == 'borewell';          // submersible pump
    final showUg     = sourceType == 'ug_tank' && ugEnabled;
    final srcTop     = pumpInside ? _motorTop : _motorBottom + 36;
    final ug         = _UgGeom.fromLitres(ohtCapacityLitres, ugCapacityLitres);
    final sceneH     = showUg
        ? _ugBodyY + ug.bodyH + 12
        : srcTop + _srcH + 10;

    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth, 560.0);
      final s = w / _sceneW;
      double frac(bool ok, int pct) =>
          ok ? (pct / 100.0).clamp(0.0, 1.0) * animValue : 0.0;

      final leftW  = (_cxs - _motorU / 2 - 14) * s;
      final rightX = (_cxs + _srcU / 2 + 14) * s;

      return Center(
        child: SizedBox(
          width: w,
          height: sceneH * s,
          child: Stack(clipBehavior: Clip.none, children: [
            // OHT artwork (its own ticks are replaced by the side ruler)
            Positioned(
              left: _lx * s, top: 0, width: _aw * s, height: _ah * s,
              child: TankArtView(
                levelPercent:    levelPercent,
                isValid:         isValid,
                inletFlowing:    inletFlowing,
                animValue:       animValue,
                wavePhase:       wavePhase,
                flowPhase:       flowPhase,
                levelMarkers:    const [],
                motorOnPercent:  motorOnPercent,
                motorOffPercent: motorOffPercent,
                showTicks:       false,
                levelColor:      levelColor,
              ),
            ),
            // UG tank: same artwork, smaller, no pipe / lid
            if (showUg)
              Positioned(
                left: ug.left * s, top: ug.boxTop * s,
                width: ug.w * s, height: _ah * ug.k * s,
                child: TankArtView(
                  levelPercent:  ugLevel,
                  isValid:       ugValid,
                  inletFlowing:  false,
                  animValue:     animValue,
                  wavePhase:     wavePhase,
                  flowPhase:     0,
                  levelMarkers:  const [],
                  showTicks:     false,
                  showPipe:      false,
                  showLid:       false,
                  levelFontSize: 120,
                  levelColor:    ugColor,
                  borderWidth:   6 / ug.k,   // same visible thickness as the OHT
                ),
              ),
            // continuous pipe work
            Positioned.fill(
              child: CustomPaint(
                painter: _ScenePipePainter(
                  s: s,
                  flowing: inletFlowing,
                  flow: flowPhase,
                  srcTop: srcTop,
                  pumpInside: pumpInside,
                  ug: showUg,
                  ugGeom: ug,
                ),
              ),
            ),
            if (!pumpInside)
              Positioned(
                left: (_cxs - _motorU / 2) * s, top: _motorTop * s,
                child: MotorArt(
                    motorState: motorState,
                    confirmedRunning: confirmedRunning,
                    size: _motorU * s),
              ),
            if (!showUg)
              Positioned(
                left: (_cxs - _srcU / 2) * s, top: srcTop * s,
                child: SourceArt(sourceType: sourceType, size: _srcU * s),
              ),
            // OHT ruler, aligned with its water window
            Positioned.fill(
              child: CustomPaint(
                painter: _RulerPainter(
                  s: s, ox: _lx, oy: 0, k: 1, rx: _ruler1X,
                  levels: levels,
                  level: levelPercent,
                  valid: isValid,
                  fraction: frac(isValid, levelPercent),
                ),
              ),
            ),
            // UG ruler (3 floats)
            if (showUg)
              Positioned.fill(
                child: CustomPaint(
                  painter: _RulerPainter(
                    s: s, ox: ug.left, oy: ug.boxTop, k: ug.k, rx: 1100,
                    levels: ugLevels,
                    level: ugLevel,
                    valid: ugValid,
                    fraction: frac(ugValid, ugLevel),
                  ),
                ),
              ),
            // labels
            Positioned(
              left: 0, width: leftW,
              top: (pumpInside ? srcTop : _motorTop) * s,
              height: (pumpInside ? _srcH : _motorH) * s,
              child: Align(alignment: Alignment.centerRight, child: motorInfo),
            ),
            if (showUg)
              Positioned(
                left: 0, width: (ug.left - 12) * s,
                top: _ugBodyY * s, height: ug.bodyH * s,
                child: Align(
                    alignment: Alignment.centerRight, child: sourceInfo),
              )
            else
              Positioned(
                left: rightX, right: 0,
                top: srcTop * s, height: _srcH * s,
                child: Align(
                    alignment: Alignment.centerLeft, child: sourceInfo),
              ),
          ]),
        ),
      );
    });
  }
}

/// Path through [pts] with rounded corners (radius [r]).
Path _poly(List<Offset> pts, double r) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length - 1; i++) {
    final a = pts[i - 1], b = pts[i], c = pts[i + 1];
    final d1 = b - a, d2 = c - b;
    final l1 = d1.distance, l2 = d2.distance;
    final rr = math.min(r, math.min(l1, l2) / 2);
    final p1 = b - d1 / l1 * rr;
    final p2 = b + d2 / l2 * rr;
    p.lineTo(p1.dx, p1.dy);
    p.quadraticBezierTo(b.dx, b.dy, p2.dx, p2.dy);
  }
  p.lineTo(pts.last.dx, pts.last.dy);
  return p;
}

Paint _stroke(double w, Color c) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeJoin = StrokeJoin.round
  ..color = c;

const Color _pipeEdge = Color(0xFF04121B);
const Color _pipeBody = Color(0xFF7D8B9B);
const Color _pipeRing = Color(0xFF5E6B7A);

/// All pipe work of the scene. Every path runs in the direction the water
/// flows, so the moving highlights simply travel along it.
class _ScenePipePainter extends CustomPainter {
  _ScenePipePainter({
    required this.s,
    required this.flowing,
    required this.flow,
    required this.srcTop,
    required this.pumpInside,
    required this.ug,
    required this.ugGeom,
  });
  final _UgGeom ugGeom;
  final double s;
  final bool   flowing;
  final double flow;
  final double srcTop;
  final bool   pumpInside;
  final bool   ug;

  void _pipe(Canvas canvas, Path path, double w) {
    canvas.drawPath(path, _stroke(w, _pipeEdge));
    canvas.drawPath(path, _stroke(w * 0.80, _pipeBody));
    if (!flowing) {
      canvas.drawPath(path,
          _stroke(w * 0.14, Colors.white.withValues(alpha: 0.55)));
      return;
    }
    canvas.drawPath(path,
        _stroke(w * 0.52, _waterBlue.withValues(alpha: 0.95)));
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final len = m.length;
    final dash = _stroke(w * 0.12, Colors.white.withValues(alpha: 0.85))
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final t = (flow + i / 4.0) % 1.0;
      final a = t * len;
      final b = math.min(a + len * 0.05, len);
      if (b > a) canvas.drawPath(m.extractPath(a, b), dash);
    }
  }

  /// Narrow union ring around a pipe joint.
  void _ring(Canvas canvas, Offset c, double w) {
    final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: w, height: 7),
        const Radius.circular(2));
    canvas.drawRRect(r, Paint()..color = _pipeRing);
    canvas.drawRRect(r, _stroke(1.6, _pipeEdge));
  }

  /// Cone that reduces the main pipe to the artwork's narrow stub.
  void _reducer(Canvas canvas) {
    Path cone(double grow) => Path()
      ..moveTo(_cxs - _pipeW / 2 - grow, _redTop)
      ..lineTo(_cxs + _pipeW / 2 + grow, _redTop)
      ..lineTo(_cxs + _stubW / 2 + grow, _redBot)
      ..lineTo(_cxs - _stubW / 2 - grow, _redBot)
      ..close();
    canvas.drawPath(cone(2), Paint()..color = _pipeEdge);
    canvas.drawPath(cone(0), Paint()..color = _pipeBody);
    if (flowing) {
      final inner = Path()
        ..moveTo(_cxs - _pipeW * 0.26, _redTop)
        ..lineTo(_cxs + _pipeW * 0.26, _redTop)
        ..lineTo(_cxs + _stubW * 0.26, _redBot)
        ..lineTo(_cxs - _stubW * 0.26, _redBot)
        ..close();
      canvas.drawPath(inner,
          Paint()..color = _waterBlue.withValues(alpha: 0.95));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);

    // tank feed pipe base → along the bottom → down to the reducer
    final main = _poly([
      const Offset(_cxs, _redTop),
      const Offset(_cxs, _runY),
      const Offset(_pipeX, _runY),
      const Offset(_pipeX, _flangeBottom),
    ], 24);
    _pipe(canvas, main, _pipeW);
    _reducer(canvas);
    _ring(canvas, const Offset(_cxs, _redTop), _pipeW + 10);

    // reducer → motor (or borewell) outlet stub
    _pipe(canvas,
        Path()
          ..moveTo(_cxs, _motorTop + 6)
          ..lineTo(_cxs, _redBot),
        _stubW);
    _ring(canvas, const Offset(_cxs, _motorTop), _stubW + 10);

    if (pumpInside) return;                 // pump sits inside the borewell

    if (ug) {
      // suction pipe dips into the UG tank
      final dipX = ugGeom.left + ugGeom.w * 0.16;
      final dipEnd = ugGeom.y(590);
      const yD = _motorBottom + 30;
      final suction = _poly([
        Offset(dipX, dipEnd),
        const Offset(dipX, yD),
        const Offset(_cxs, yD),
        const Offset(_cxs, _motorBottom - 6),
      ], 18);
      _pipe(canvas, suction, _stubW * 1.25);
      _ring(canvas, const Offset(_cxs, _motorBottom), _stubW * 1.25 + 10);
    } else {
      // source outlet → motor inlet
      final link = Path()
        ..moveTo(_cxs, srcTop + 6)
        ..lineTo(_cxs, _motorBottom - 6);
      _pipe(canvas, link, _stubW);
    }
  }

  @override
  bool shouldRepaint(_ScenePipePainter o) => true;
}

/// Level ruler beside a tank. Ticks sit at the configured steps, at
/// y = top + height * (1 - step/100) of the tank's water window, and a knob
/// follows the live water surface. Drawn in tank art units: [ox],[oy] place
/// the artwork in the scene and [k] scales it (1 for the OHT).
class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.s,
    required this.ox,
    required this.oy,
    required this.k,
    required this.rx,
    required this.levels,
    required this.level,
    required this.valid,
    required this.fraction,
  });
  final double    s, ox, oy, k, rx;
  final List<int> levels;
  final int       level;
  final bool      valid;
  final double    fraction;

  double _y(int pct) => _wt + _wh * (1.0 - pct / 100.0);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    canvas.translate(ox, oy);
    canvas.scale(k, k);
    final u = 1 / (s * k);                 // one logical pixel in art units
    final x = rx;
    final fillColor = AppColors.forStage(levelStageFor(level, levels));
    final surfaceY = _wb - _wh * fraction;

    // track + filled part
    canvas.drawLine(Offset(x, _wt), Offset(x, _wb),
        Paint()
          ..color = AppColors.border
          ..strokeWidth = 4 * u
          ..strokeCap = StrokeCap.round);
    if (fraction > 0) {
      canvas.drawLine(Offset(x, surfaceY), Offset(x, _wb),
          Paint()
            ..color = fillColor
            ..strokeWidth = 4 * u
            ..strokeCap = StrokeCap.round);
    }

    // ticks + labels
    for (final p in levels) {
      if (p <= 0 || p > 100) continue;
      final y = _y(p);
      final reached = valid && level >= p;
      canvas.drawLine(Offset(x - 5 * u, y), Offset(x + 5 * u, y),
          Paint()
            ..color = reached
                ? AppColors.forStage(levelStageFor(p, levels))
                : const Color(0xFF9AA8B6)
            ..strokeWidth = 2 * u);
      final tp = TextPainter(
        text: TextSpan(
            text: '$p%',
            style: TextStyle(
                fontSize: 9.5 * u,
                fontWeight: reached ? FontWeight.w800 : FontWeight.w600,
                color: reached
                    ? AppColors.textPrimary
                    : AppColors.textSecondary)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 8 * u, y - tp.height / 2));
    }

    // knob on the live water surface
    if (fraction > 0) {
      canvas.drawCircle(Offset(x, surfaceY), 5.5 * u,
          Paint()..color = Colors.white);
      canvas.drawCircle(
          Offset(x, surfaceY),
          5.5 * u,
          Paint()
            ..color = fillColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 * u);
    }
  }

  @override
  bool shouldRepaint(_RulerPainter o) => true;
}
