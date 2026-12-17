import 'package:flutter/material.dart';

// Designed water-source and motor illustrations (assets/sources, assets/motor).
// Every image is a 1024 x 1024 design with a transparent band of 80 px above
// the pipe stubs (and 80 px below the motor's inlet stub). The helpers below
// crop that band so the stubs sit exactly on the edge of the widget and the
// animated FlowPipe can join them seamlessly.

const double _band = 80 / 1024;  // transparent margin above/below the stubs
const double _stub = 43 / 1024;  // pipe stub width relative to image width

/// Width of a [FlowPipe] that matches the stubs of an image drawn at [size].
double stubWidth(double size) => size * _stub;

String sourceAsset(String sourceType) => 'assets/sources/$sourceType.png';

/// Water source illustration. Its outlet stub is at the top edge.
class SourceArt extends StatelessWidget {
  const SourceArt({super.key, required this.sourceType, required this.size});
  final String sourceType;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * (1 - _band),
      child: ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1 - _band,
          child: Image.asset(
            sourceAsset(sourceType),
            width: size,
            height: size,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) =>
                SizedBox(width: size, height: size),
          ),
        ),
      ),
    );
  }
}

/// Pump illustration whose status light follows the motor state.
/// Outlet stub at the top edge, inlet stub at the bottom edge.
class MotorArt extends StatelessWidget {
  const MotorArt({
    super.key,
    required this.motorState,
    required this.confirmedRunning,
    required this.size,
  });
  final String motorState;
  final bool   confirmedRunning;
  final double size;

  static String assetFor(String state, bool running) {
    if (state == 'fault')    return 'assets/motor/motor_fault.png';
    if (state == 'cooldown') return 'assets/motor/motor_cooldown.png';
    if (running)             return 'assets/motor/motor_running.png';
    return 'assets/motor/motor_idle.png';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * (1 - 2 * _band),
      child: ClipRect(
        child: Align(
          alignment: Alignment.center,
          heightFactor: 1 - 2 * _band,
          child: Image.asset(
            assetFor(motorState, confirmedRunning),
            width: size,
            height: size,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) =>
                SizedBox(width: size, height: size),
          ),
        ),
      ),
    );
  }
}

/// Vertical pipe piece between tank / motor / source. Looks like the pipe
/// stubs in the artwork; when [isFlowing] water runs upward inside it.
class FlowPipe extends StatelessWidget {
  const FlowPipe({
    super.key,
    required this.width,
    required this.height,
    required this.flowValue,
    required this.isFlowing,
  });
  final double width;
  final double height;
  final double flowValue;
  final bool   isFlowing;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
            painter: _FlowPipePainter(flowValue, isFlowing)),
      );
}

class _FlowPipePainter extends CustomPainter {
  const _FlowPipePainter(this.flow, this.flowing);
  final double flow;
  final bool   flowing;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // dark outline, grey body, thin highlight (same as the artwork stubs)
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFF04121B));
    canvas.drawRect(Rect.fromLTWH(w * 0.16, 0, w * 0.68, h),
        Paint()..color = const Color(0xFF7D8B9B));
    canvas.drawRect(Rect.fromLTWH(w * 0.36, 0, w * 0.10, h),
        Paint()..color = Colors.white.withValues(alpha: 0.80));

    if (!flowing) return;
    canvas.drawRect(Rect.fromLTWH(w * 0.28, 0, w * 0.44, h),
        Paint()..color = const Color(0xFF4FC3F7).withValues(alpha: 0.95));
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = w * 0.14
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final phase = (flow + i / 3.0) % 1.0;
      final y = h * (1.0 - phase);
      canvas.drawLine(Offset(w / 2, y.clamp(0.0, h)),
          Offset(w / 2, (y - h * 0.2).clamp(0.0, h)), dash);
    }
  }

  @override
  bool shouldRepaint(_FlowPipePainter o) =>
      o.flow != flow || o.flowing != flowing;
}
