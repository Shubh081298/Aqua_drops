import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../models/level_stage.dart';
import 'flow_art.dart';

// ═════════════════════════════════════════════════════════════════════════════
// WATER SYSTEM SCENE
//
//   Left column (drawing)          Right column (status, one aligned edge)
//     overhead tank + ruler          overhead tank status
//     motor                          motor state
//     source / UG tank + ruler       source / UG tank status
//
// Tanks are drawn in code as upright cylinders, a little taller than wide
// like a real roof tank. All positions are design units on a 320 wide board,
// scaled to the available width.
// ═════════════════════════════════════════════════════════════════════════════
const double _sceneW = 320;
const double _maxW   = 400;            // largest on-screen width
const double _cx     = 96;             // centre line of the left column
const double _infoX  = 214;            // left edge of the status column (clear of the UG ruler labels)

const double _ohtW = 120, _ohtH = 140, _ohtTop = 46, _ohtRy = 10;
const double _ugW0 = 118, _ugH0 = 80, _ugRy = 9;

const double _motorU = 100;            // motor image width
const double _srcU   = 197;            // source image width (+16%; UG tank is drawn separately)
const double _band   = 80 / 1024;      // transparent band in the art
const double _motorH = _motorU * (1 - 2 * _band);
const double _srcH   = _srcU * (1 - _band);
const double _stubW  = _motorU * 43 / 1024;
const double _pipeW  = 9;
const double _riserX = 14;             // vertical feed pipe, left of the tank
const double _spoutX = _cx - 32;
const double _spoutY = 36;
const double _runY   = _ohtTop + _ohtH + _ohtRy + 12;
const double _motorTop    = _runY + 12;
const double _motorBottom = _motorTop + _motorH;
const double _ugTop       = _motorBottom + 44;
// The motor art's outlet stub ends about 9 units above _motorBottom; the inlet
// pipe starts there so it overlaps the stub instead of leaving a gap.
const double _inletTop    = _motorBottom - 12;
// The source art's inlet stub starts about 15 units below its top edge.
const double _srcStubDy   = _srcU * 18 / 170;

const Color _waterBlue = Color(0xFF4FC3F7);
const Color _ledOn     = Color(0xFF2EE66B);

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
    required this.ohtInfo,
    required this.motorInfo,
    required this.sourceInfo,
    this.dimmed = false,
    this.ugEnabled = false,
    this.ugLevel = 0,
    this.ugValid = false,
    this.ugLevels = const [20, 50, 100],
    this.levelColor,
    this.ugColor,
    this.animValue = 1.0,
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
  final Widget    ohtInfo;           // status beside the overhead tank
  final Widget    motorInfo;         // status beside the motor
  final Widget    sourceInfo;        // status beside the source / UG tank
  final bool      dimmed;            // hub offline: fade the drawing only
  final bool      ugEnabled;         // UG level monitoring on
  final int       ugLevel;
  final bool      ugValid;
  final List<int> ugLevels;          // UG float steps (3 floats)
  final Color?    levelColor;        // OHT water colour (stage based)
  final Color?    ugColor;           // UG water colour (stage based)
  final double    animValue;
  final double    flowPhase;
  final int?      motorOnPercent;
  final int?      motorOffPercent;

  @override
  Widget build(BuildContext context) {
    final pumpInside = sourceType == 'borewell';          // submersible pump
    final showUg     = sourceType == 'ug_tank' && ugEnabled;
    final srcTop     = pumpInside ? _motorTop : _motorBottom + 18;

    // UG tank size follows its capacity against the roof tank.
    final k = (ohtCapacityLitres > 0 && ugCapacityLitres > 0)
        ? math.sqrt(ugCapacityLitres / ohtCapacityLitres)
            .clamp(0.85, 1.15).toDouble()
        : 1.0;
    final ugW = _ugW0 * k, ugH = _ugH0 * k;
    final sceneH = showUg
        ? math.max(_ugTop + ugH + _ugRy, _ugTop - 12 + 112) + 4
        : srcTop + _srcH + 6;

    double frac(bool ok, int pct) =>
        ok ? (pct / 100.0).clamp(0.0, 1.0) * animValue : 0.0;
    final ohtFraction = frac(isValid, levelPercent);
    final ugFraction  = frac(ugValid, ugLevel);
    final fade = dimmed ? 0.55 : 1.0;

    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth, _maxW);
      final s = w / _sceneW;

      // One status slot in the right column. Shrinks rather than overflows.
      Widget slot(double top, double height, Widget child) => Positioned(
            left: _infoX * s, right: 0,
            top: top * s, height: height * s,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: child),
          );

      return Center(
        child: SizedBox(
          width: w,
          height: sceneH * s,
          child: Stack(clipBehavior: Clip.none, children: [
            // tanks, pipes, motor, source and rulers
            Positioned.fill(
              child: Opacity(
                opacity: fade,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TankPainter(
                        s: s,
                        body: const Rect.fromLTWH(
                            _cx - _ohtW / 2, _ohtTop, _ohtW, _ohtH),
                        ry: _ohtRy,
                        fraction: ohtFraction,
                        level: levelPercent,
                        color: levelColor ?? AppColors.forLevel(levelPercent),
                        sensorWet: inletFlowing,
                        motorOn: motorOnPercent,
                        motorOff: motorOffPercent,
                      ),
                    ),
                  ),
                  if (showUg)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TankPainter(
                          s: s,
                          body: Rect.fromLTWH(
                              _cx - ugW / 2, _ugTop, ugW, ugH),
                          ry: _ugRy,
                          fraction: ugFraction,
                          level: ugLevel,
                          color: ugColor ?? AppColors.forLevel(ugLevel),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ScenePipePainter(
                        s: s,
                        flowing: inletFlowing,
                        flow: flowPhase,
                        surfaceY: _ohtTop + _ohtH * (1 - ohtFraction),
                        srcTop: srcTop,
                        pumpInside: pumpInside,
                        ugRect: showUg
                            ? Rect.fromLTWH(_cx - ugW / 2, _ugTop, ugW, ugH)
                            : null,
                      ),
                    ),
                  ),
                  if (!pumpInside)
                    Positioned(
                      left: (_cx - _motorU / 2) * s, top: _motorTop * s,
                      child: MotorArt(
                          motorState: motorState,
                          confirmedRunning: confirmedRunning,
                          size: _motorU * s),
                    ),
                  if (!showUg)
                    Positioned(
                      left: (_cx - _srcU / 2) * s, top: srcTop * s,
                      child: SourceArt(
                          sourceType: sourceType, size: _srcU * s),
                    ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ScenePipePainter(
                        s: s,
                        flowing: inletFlowing,
                        flow: flowPhase,
                        surfaceY: _ohtTop + _ohtH * (1 - ohtFraction),
                        srcTop: srcTop,
                        pumpInside: pumpInside,
                        inlet: true,
                        ugRect: showUg
                            ? Rect.fromLTWH(_cx - ugW / 2, _ugTop, ugW, ugH)
                            : null,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RulerPainter(
                        s: s,
                        x: _cx + _ohtW / 2 + 10,
                        top: _ohtTop,
                        height: _ohtH,
                        levels: levels,
                        level: levelPercent,
                        valid: isValid,
                        fraction: ohtFraction,
                      ),
                    ),
                  ),
                  if (showUg)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RulerPainter(
                          s: s,
                          x: _cx + ugW / 2 + 10,
                          top: _ugTop,
                          height: ugH,
                          levels: ugLevels,
                          level: ugLevel,
                          valid: ugValid,
                          fraction: ugFraction,
                        ),
                      ),
                    ),
                ]),
              ),
            ),

            // status column
            slot(_ohtTop - 14, _ohtH + 24, ohtInfo),
            if (pumpInside) ...[
              slot(srcTop, _srcH / 2, motorInfo),
              slot(srcTop + _srcH / 2, _srcH / 2, sourceInfo),
            ] else ...[
              slot(_motorTop, _motorH, motorInfo),
              if (showUg)
                slot(_ugTop - 12, 112, sourceInfo)
              else
                slot(srcTop, _srcH, sourceInfo),
            ],
          ]),
        ),
      );
    });
  }
}

/// Upright ribbed tank with a cut-away view of the water inside.
/// [body] is the water window: its top is 100% and its bottom is 0%.
class _TankPainter extends CustomPainter {
  _TankPainter({
    required this.s,
    required this.body,
    required this.ry,
    required this.fraction,
    required this.level,
    required this.color,
    this.sensorWet,
    this.motorOn,
    this.motorOff,
  });
  final double s, ry, fraction;
  final Rect   body;
  final int    level;
  final Color  color;
  final bool?  sensorWet;            // null = no status sensor on this tank
  final int?   motorOn, motorOff;    // Auto mode thresholds

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    final l = body.left, r = body.right, t = body.top, b = body.bottom;
    final cx = body.center.dx;
    Rect ring(double y) =>
        Rect.fromCenter(center: Offset(cx, y), width: body.width, height: ry * 2);

    final shell = Path()
      ..moveTo(l, t)
      ..lineTo(l, b)
      ..arcTo(ring(b), math.pi, -math.pi, false)
      ..lineTo(r, t)
      ..arcTo(ring(t), 0, -math.pi, false)
      ..close();

    // empty inside
    canvas.drawPath(shell, Paint()
      ..shader = const LinearGradient(colors: [
        Color(0xFF3D4752), Color(0xFF687482), Color(0xFF333B45),
      ], stops: [0.0, 0.35, 1.0]).createShader(body));

    // water
    final surface = b - body.height * fraction;
    if (fraction > 0) {
      canvas.save();
      canvas.clipPath(shell);
      final water = Rect.fromLTRB(l, surface, r, b + ry);
      canvas.drawRect(water, Paint()..color = color.withValues(alpha: 0.92));
      canvas.drawRect(water, Paint()
        ..shader = LinearGradient(colors: [
          Colors.black.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0.22),
          Colors.black.withValues(alpha: 0.22),
        ], stops: const [0.0, 0.35, 1.0]).createShader(water));
      canvas.drawOval(ring(surface),
          Paint()..color = Colors.white.withValues(alpha: 0.28));
      canvas.restore();
    }

    // moulded ribs
    for (var i = 1; i < 5; i++) {
      final y = t + body.height * i / 5;
      canvas.drawArc(ring(y), 0, math.pi, false,
          _stroke(2, Colors.black.withValues(alpha: 0.16)));
      canvas.drawArc(ring(y + 2), 0, math.pi, false,
          _stroke(1, Colors.white.withValues(alpha: 0.14)));
    }
    canvas.drawPath(shell, _stroke(1.2, const Color(0xFF2A313A)));

    // top and lid
    canvas.drawOval(ring(t), Paint()..color = const Color(0xFF515C69));
    canvas.drawOval(ring(t), _stroke(1.2, const Color(0xFF2A313A)));
    final capRect = Rect.fromCenter(
        center: Offset(cx, t - 9), width: body.width * 0.34, height: ry);
    canvas.drawRect(
        Rect.fromLTRB(capRect.left, t - 9, capRect.right, t - 2),
        Paint()..color = const Color(0xFF3A434E));
    canvas.drawOval(capRect, Paint()..color = const Color(0xFF677382));
    canvas.drawOval(capRect, _stroke(1, const Color(0xFF2A313A)));
    if (sensorWet != null) {
      final led = Offset(cx, t - 12);
      canvas.drawCircle(led, 4.5, Paint()..color = const Color(0xFF2A313A));
      canvas.drawCircle(led, 3,
          Paint()..color = sensorWet! ? _ledOn : const Color(0xFF9AA8B6));
    }

    // motor thresholds (Auto mode): small arrows on the left wall
    void marker(int? pct, Color c, bool down) {
      if (pct == null || pct <= 0 || pct > 100) return;
      final y = b - body.height * pct / 100;
      final dy = down ? -7.0 : 7.0;
      canvas.drawPath(
          Path()
            ..moveTo(l + 4, y + dy)
            ..lineTo(l + 14, y + dy)
            ..lineTo(l + 9, y)
            ..close(),
          Paint()..color = c);
    }
    marker(motorOn, const Color(0xFFEF4444), true);
    marker(motorOff, const Color(0xFF22C55E), false);

    // level text inside the water
    if (body.height * fraction > 30) {
      final tp = TextPainter(
        text: TextSpan(
            text: '$level%',
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                shadows: [Shadow(color: Colors.black45, blurRadius: 6)])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(cx - tp.width / 2, (surface + b) / 2 - tp.height / 2 + 3));
    }
  }

  @override
  bool shouldRepaint(_TankPainter o) => true;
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
const Color _pipeBody = Color(0xFF9AA8B6);

/// All pipe work of the scene. Every path runs in the direction the water
/// flows, so the moving highlights simply travel along it.
class _ScenePipePainter extends CustomPainter {
  _ScenePipePainter({
    required this.s,
    required this.flowing,
    required this.flow,
    required this.surfaceY,
    required this.srcTop,
    this.inlet = false,
    required this.pumpInside,
    required this.ugRect,
  });
  final double s, flow, surfaceY, srcTop;
  /// true: only the source → motor pipe, painted over the motor and source
  /// pictures (their white edges hid its ends); false: everything else.
  final bool inlet;
  final bool   flowing, pumpInside;
  final Rect?  ugRect;

  void _pipe(Canvas canvas, Path path, double w) {
    canvas.drawPath(path, _stroke(w, _pipeEdge));
    canvas.drawPath(path, _stroke(w * 0.76, _pipeBody));
    if (!flowing) {
      canvas.drawPath(path,
          _stroke(w * 0.16, Colors.white.withValues(alpha: 0.55)));
      return;
    }
    canvas.drawPath(path, _stroke(w * 0.52, _waterBlue));
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final dash = _stroke(w * 0.16, Colors.white.withValues(alpha: 0.85))
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = ((flow + i / 4.0) % 1.0) * m.length;
      final b = math.min(a + m.length * 0.05, m.length);
      if (b > a) canvas.drawPath(m.extractPath(a, b), dash);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    if (inlet) { _paintInlet(canvas); return; }

    // pump (or borewell) → feed pipe → spout above the roof tank
    _pipe(canvas,
        _poly([
          Offset(_cx, pumpInside ? srcTop + 4 : _motorTop + 3),
          const Offset(_cx, _runY),
          const Offset(_riserX, _runY),
          const Offset(_riserX, 12),
          const Offset(_spoutX, 12),
          const Offset(_spoutX, _spoutY),
        ], 12),
        _pipeW);

    // water falling into the tank
    if (flowing) {
      canvas.drawLine(const Offset(_spoutX, _spoutY), Offset(_spoutX, surfaceY),
          _stroke(3 + math.sin(flow * 2 * math.pi) * 0.5, _waterBlue)
            ..strokeCap = StrokeCap.round);
    }

  }

  void _paintInlet(Canvas canvas) {
    if (pumpInside) return;                 // pump sits inside the borewell

    final ug = ugRect;
    if (ug != null) {
      // suction pipe dips into the UG tank
      final dipX = ug.left + ug.width * 0.2;
      const yD = _ugTop - 24;
      _pipe(canvas,
          _poly([
            Offset(dipX, ug.bottom - 10),
            Offset(dipX, yD),
            const Offset(_cx, yD),
            const Offset(_cx, _inletTop),
          ], 10),
          _stubW * 1.6);
    } else {
      // source outlet → motor inlet
      _pipe(canvas,
          Path()
            ..moveTo(_cx, srcTop + _srcStubDy)
            ..lineTo(_cx, _inletTop),
          _srcU * 43 / 1024);             // same width as the art's stub
    }
  }

  @override
  bool shouldRepaint(_ScenePipePainter o) => true;
}

/// Level ruler beside a tank. Ticks sit at the configured steps and a knob
/// follows the live water surface.
class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.s,
    required this.x,
    required this.top,
    required this.height,
    required this.levels,
    required this.level,
    required this.valid,
    required this.fraction,
  });
  final double    s, x, top, height, fraction;
  final List<int> levels;
  final int       level;
  final bool      valid;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(s, s);
    final u = 1 / s;                       // one logical pixel in design units
    final bottom = top + height;
    double yOf(int pct) => bottom - height * pct / 100.0;
    final fillColor = AppColors.forStage(levelStageFor(level, levels));
    final surfaceY = bottom - height * fraction;

    void rail(double from, Color c) =>
        canvas.drawLine(Offset(x, from), Offset(x, bottom),
            _stroke(4 * u, c)..strokeCap = StrokeCap.round);
    rail(top, AppColors.border);
    if (fraction > 0) rail(surfaceY, fillColor);

    for (final p in levels) {
      if (p <= 0 || p > 100) continue;
      final y = yOf(p);
      final reached = valid && level >= p;
      canvas.drawLine(Offset(x - 4 * u, y), Offset(x + 4 * u, y),
          _stroke(2 * u, reached
              ? AppColors.forStage(levelStageFor(p, levels))
              : const Color(0xFF9AA8B6)));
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
      tp.paint(canvas, Offset(x + 7 * u, y - tp.height / 2));
    }

    if (fraction > 0) {
      canvas.drawCircle(Offset(x, surfaceY), 5 * u, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(x, surfaceY), 5 * u, _stroke(2.2 * u, fillColor));
    }
  }

  @override
  bool shouldRepaint(_RulerPainter o) => true;
}
