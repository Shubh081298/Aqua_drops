import 'package:flutter/material.dart';
import 'models/level_stage.dart';

/// Central color palette — Aqua Drops / Water Level Monitor
abstract final class AppColors {
  // ── Brand ──────────────────────────────────────────────────────
  static const Color primary     = Color(0xFF102D4A); // Deep navy (spec)
  static const Color secondary   = Color(0xFF1677B8); // Water blue (spec)
  static const Color waterFill   = Color(0xFF64C7F2); // Light Blue fill

  // ── Backgrounds ────────────────────────────────────────────────
  static const Color background  = Color(0xFFF4F7FA); // Page bg (spec)
  static const Color card        = Color(0xFFFFFFFF);
  static const Color cardSubtle  = Color(0xFFF0F5FB);

  // ── Status ─────────────────────────────────────────────────────
  static const Color success     = Color(0xFF219653);
  static const Color warning     = Color(0xFFF2A900);
  static const Color critical    = Color(0xFFDC4545);
  static const Color info        = Color(0xFF29B6F6);

  // ── Text ───────────────────────────────────────────────────────
  static const Color textPrimary   = Color(0xFF172B4D);
  static const Color textSecondary = Color(0xFF4A5D70);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textDisabled  = Color(0xFFB0BAC9);

  // ── Border / Divider ───────────────────────────────────────────
  static const Color border        = Color(0xFFDCE4EC); // spec
  static const Color divider       = Color(0xFFEEF2F7);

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
