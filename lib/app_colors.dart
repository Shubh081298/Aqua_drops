import 'package:flutter/material.dart';
import 'models/level_stage.dart';

/// Central color palette — Aqua Drops / Water Level Monitor
abstract final class AppColors {
  /// True while the dark theme is showing. Set once per frame by the app root
  /// (see main.dart); every themed colour below reads it.
  static bool dark = false;

  static Color _p(Color light, Color dk) => dark ? dk : light;

  // ── Brand ──────────────────────────────────────────────────────
  static Color get primary   => _p(const Color(0xFF102D4A), const Color(0xFF3A86D1)); // navy / lifted blue
  static Color get secondary => _p(const Color(0xFF1677B8), const Color(0xFF4DA3E8)); // water blue
  static const Color waterFill   = Color(0xFF64C7F2); // Light Blue fill

  // ── Backgrounds ────────────────────────────────────────────────
  static Color get background => _p(const Color(0xFFF4F7FA), const Color(0xFF0A111A)); // page
  static Color get card       => _p(const Color(0xFFFFFFFF), const Color(0xFF131D2A));
  static Color get cardSubtle => _p(const Color(0xFFF0F5FB), const Color(0xFF182435));

  // Soft tinted boxes (error / ok / warning / info banners)
  static Color get tintRed   => _p(const Color(0xFFFFEBEB), const Color(0xFF2B1B21));
  static Color get tintGreen => _p(const Color(0xFFE8F8EF), const Color(0xFF14281F));
  static Color get tintAmber => _p(const Color(0xFFFFF8E1), const Color(0xFF2B2416));
  static Color get tintBlue  => _p(const Color(0xFFE8F4FD), const Color(0xFF152739));

  // ── Status ─────────────────────────────────────────────────────
  static const Color success     = Color(0xFF219653);
  static const Color warning     = Color(0xFFF2A900);
  static const Color critical    = Color(0xFFDC4545);
  static const Color info        = Color(0xFF29B6F6);

  // ── Text ───────────────────────────────────────────────────────
  static Color get textPrimary   => _p(const Color(0xFF172B4D), const Color(0xFFE6EDF5));
  static Color get textSecondary => _p(const Color(0xFF4A5D70), const Color(0xFF9AAEC3));
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static Color get textDisabled  => _p(const Color(0xFFB0BAC9), const Color(0xFF5B6E83));

  // ── Border / Divider ───────────────────────────────────────────
  static Color get border        => _p(const Color(0xFFDCE4EC), const Color(0xFF243447));
  /// Clear outline around the main cards (near-black in light mode).
  static Color get outline       => _p(const Color(0xFF1B2733), const Color(0xFF6C8296));
  static Color get divider       => _p(const Color(0xFFEEF2F7), const Color(0xFF1B2838));

  // ── Water Level — per step ─────────────────────────────────────
  static const Color levelEmpty    = Color(0xFFDC4545); // red — same as Low
  static const Color levelLow      = Color(0xFFDC4545); // red
  static const Color levelHalf     = Color(0xFFF2A900); // amber
  static const Color levelGood     = Color(0xFF29B6F6); // water blue
  static const Color levelHigh     = Color(0xFF1769AA); // deep blue
  static const Color levelFull     = Color(0xFF219653); // green

  // ── Motor Status ───────────────────────────────────────────────
  static const Color motorIdle     = Color(0xFF718096);
  static const Color motorRequested= Color(0xFFF2A900); // amber — waiting CT
  static const Color motorRunning  = Color(0xFF219653); // green — confirmed
  static const Color motorCooldown = Color(0xFF29B6F6); // blue
  static const Color motorFault    = Color(0xFFDC4545); // red

  // ── Inlet ──────────────────────────────────────────────────────
  static const Color inletFlowing  = Color(0xFF29B6F6);
  static const Color inletNoFlow   = Color(0xFFB0BAC9);

  /// Colour for a float-based level stage (Empty and Low are both red).
  static Color forStage(LevelStage s) => switch (s) {
    LevelStage.empty || LevelStage.low => levelLow,
    LevelStage.half                    => levelHalf,
    LevelStage.high                    => levelGood,
    LevelStage.full                    => levelFull,
  };

  /// Water level fill color for a given discrete percent.
  static Color forLevel(int percent) => switch (percent) {
    0        => levelEmpty,
    <= 25    => levelLow,
    <= 50    => levelHalf,
    <= 75    => levelGood,
    <= 99    => levelHigh,
    _        => levelFull,
  };

  /// Motor state color.
  static Color forMotorState(String state, bool confirmed) {
    return switch (state) {
      'idle'      => motorIdle,
      'requested' => motorRequested,
      'running'   => confirmed ? motorRunning : motorRequested,
      'stopping'  => motorRequested,
      'cooldown'  => motorCooldown,
      'fault'     => motorFault,
      _           => motorIdle,
    };
  }

  /// CT current bar color.
  static Color forCurrent(double amps) {
    if (amps < 0.5)  return motorIdle;
    if (amps < 8.0)  return motorRunning;
    if (amps < 10.0) return warning;
    return critical;
  }
}
