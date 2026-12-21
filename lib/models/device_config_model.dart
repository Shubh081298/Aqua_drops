import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';
import 'level_stage.dart';

class DeviceConfigModel {
  const DeviceConfigModel({
    required this.operatingMode,
    required this.minLevelPercent,
    required this.maxLevelPercent,
    required this.motorEnabled,
    required this.cooldownMinutes,
    this.configVersion           = 1,
    this.tankCapacityLitres      = 1000,
    this.levelPercentages        = const [25, 50, 75, 100],
    this.sourceType              = 'open_well',
    this.sourceName              = '',
    this.ugTankEnabled           = false,
    this.ugTankCapacityLitres    = 2000,
    this.ugLevelPercentages      = defaultUgLevels,
    this.alertLowLevelPct        = 15,
    this.alertMotorOverloadAmps  = 10.0,
    this.alertOfflineMinutes     = 15,
    this.buzzerNodeOffline       = true,
    this.motorPhases             = 1,
    this.inletWaitSeconds        = 0,
    this.maxRunMinutes           = defaultMaxRunMinutes,
    this.noRiseMinutes           = 0,
    this.startGraceSeconds       = defaultStartGraceSeconds,
  });

  final String      operatingMode;
  final int         minLevelPercent;        // motor-on threshold
  final int         maxLevelPercent;        // motor-off threshold
  final bool        motorEnabled;
  final int         cooldownMinutes;
  final int         configVersion;
  final int         tankCapacityLitres;
  final List<int>   levelPercentages;       // e.g. [25,50,75,100] or [20,50,100]
  final String      sourceType;             // 'open_well' | 'ug_tank' | 'borewell' | …
  final String      sourceName;
  final bool        ugTankEnabled;          // whether hub monitors underground tank
  final int         ugTankCapacityLitres;   // underground tank capacity
  final List<int>   ugLevelPercentages;     // UG tank: % at the bottom, middle, top float (3 floats on the hub)
  final int         alertLowLevelPct;       // alert when level drops below this %
  final double      alertMotorOverloadAmps; // alert when motor current exceeds this A
  final int         alertOfflineMinutes;    // alert when hub is silent for this many minutes
  /// Hub fw 2.6.3+. false = the hub does not beep for "tank node offline"
  /// (the alert is still raised and shown in the app). Missing = true.
  final bool        buzzerNodeOffline;
  final int         motorPhases;            // 1 = single-phase (1 CT), 3 = three-phase (3 CTs)
  /// Inlet no-water rule (hub fw 2.3.0+): motor running and no water at the
  /// inlet probe for this many seconds → motor fault "dry run". 0 = off.
  /// Set per site (pipe length). Valid: 0, or [inletWaitMinSeconds]..[inletWaitMaxSeconds].
  final int         inletWaitSeconds;
  static const int  inletWaitMinSeconds = 10;
  static const int  inletWaitMaxSeconds = 1800;

  /// Hub fw 2.5.0+. Motor stops with a fault after running this long. 10..360.
  final int         maxRunMinutes;
  static const int  defaultMaxRunMinutes = 120;
  static const int  maxRunMinMinutes     = 10;
  static const int  maxRunMaxMinutes     = 360;

  /// Hub fw 2.5.0+. "Level not rising": a float step taking longer than this → fault.
  /// 0 = automatic (the hub learns the normal fill speed). Else 5..240.
  final int         noRiseMinutes;
  static const int  noRiseMinMinutes     = 5;
  static const int  noRiseMaxMinutes     = 240;

  /// Hub fw 2.5.0+. First seconds of a run (DOL inrush / star-delta "star" time):
  /// overload trips only above 3 × the overload setting. 0..20, set by the electrician.
  final int         startGraceSeconds;
  static const int  defaultStartGraceSeconds = 5;
  static const int  startGraceMaxSeconds     = 20;

  /// Hub never uses a cooldown below this (fw 2.5.0+).
  static const int  cooldownMinMinutes   = 2;
  /// Overload setting the hub accepts (fw 2.5.0+); other values are ignored by the hub.
  static const double overloadMinAmps    = 0.5;
  static const double overloadMaxAmps    = 200.0;

  int get levelCount => levelPercentages.length;

  /// UG tank has exactly 3 float sensors (wired to the hub).
  static const List<int> defaultUgLevels = [20, 50, 100];

  /// OHT stage from status.waterLevelPercent (by float, see level_stage.dart).
  LevelStage ohtStage(int percent) => levelStageFor(percent, levelPercentages);

  /// UG tank stage from status.ugTankLevelPercent (3 floats).
  LevelStage ugStage(int percent) => levelStageFor(percent, ugLevelPercentages);

  /// UG monitoring really in use: switched on AND the water source is the UG
  /// tank. The hub (fw 2.6.1+) applies the same rule, so show UG parts
  /// (card, chip, float settings) only when this is true.
  bool get ugActive =>
      ugTankEnabled && sourceType == AppConstants.sourceUgTank;

  bool get isAuto       => operatingMode == AppConstants.modeAuto;
  bool get isManual     => operatingMode == AppConstants.modeManual;
  bool get isStatusOnly => operatingMode == AppConstants.modeStatusOnly;

  int volumeAtPercent(int pct) =>
      (tankCapacityLitres * pct / 100).round();

  factory DeviceConfigModel.defaults() => const DeviceConfigModel(
    operatingMode:            AppConstants.modeAuto,
    minLevelPercent:          AppConstants.defaultMinLevel,
    maxLevelPercent:          AppConstants.defaultMaxLevel,
    motorEnabled:             true,
    cooldownMinutes:          AppConstants.defaultCooldownMin,
    tankCapacityLitres:       1000,
    levelPercentages:         [25, 50, 75, 100],
    sourceType:               'open_well',
    sourceName:               '',
    ugTankEnabled:            false,
    ugTankCapacityLitres:     2000,
    alertLowLevelPct:         15,
    alertMotorOverloadAmps:   10.0,
    alertOfflineMinutes:      15,
  );

  factory DeviceConfigModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};

    // Parse level percentages — fall back to count-based defaults
    final rawLevels = d['levelPercentages'];
    final List<int> levels;
    if (rawLevels is List && rawLevels.isNotEmpty) {
      levels = rawLevels.map((e) => (e as num).toInt()).toList();
    } else {
      final count = (d['levelCount'] as num?)?.toInt() ?? 4;
      levels = count == 3 ? [20, 50, 100] : [25, 50, 75, 100];
    }

    return DeviceConfigModel(
      operatingMode:      d['operatingMode']       as String? ?? AppConstants.modeAuto,
      minLevelPercent:    (d['minLevelPercent']    as num?)?.toInt() ?? 25,
      maxLevelPercent:    (d['maxLevelPercent']    as num?)?.toInt() ?? 100,
      motorEnabled:       d['motorEnabled']         as bool?   ?? true,
      cooldownMinutes:    (d['cooldownMinutes']    as num?)?.toInt() ?? 10,
      configVersion:      (d['configVersion']      as num?)?.toInt() ?? 1,
      tankCapacityLitres: (d['tankCapacityLitres'] as num?)?.toInt() ?? 1000,
      levelPercentages:   levels,
      sourceType:            d['sourceType']              as String? ?? 'open_well',
      sourceName:            d['sourceName']              as String? ?? '',
      ugTankEnabled:           d['ugTankEnabled']            as bool?   ?? false,
      ugTankCapacityLitres:    (d['ugTankCapacityLitres']   as num?)?.toInt() ?? 2000,
      ugLevelPercentages:      _parseUgLevels(d['ugLevelPercentages']),
      alertLowLevelPct:        (d['alertLowLevelPct']       as num?)?.toInt() ?? 15,
      alertMotorOverloadAmps:  (d['alertMotorOverloadAmps'] as num?)?.toDouble() ?? 10.0,
      alertOfflineMinutes:     (d['alertOfflineMinutes']    as num?)?.toInt() ?? 15,
      buzzerNodeOffline:       d['buzzerNodeOffline']        as bool?   ?? true,
      motorPhases:             ((d['motorPhases'] as num?)?.toInt() ?? 1) == 3 ? 3 : 1,
      inletWaitSeconds:        (d['inletWaitSeconds']       as num?)?.toInt() ?? 0,
      maxRunMinutes:           (d['maxRunMinutes']          as num?)?.toInt() ?? defaultMaxRunMinutes,
      noRiseMinutes:           (d['noRiseMinutes']          as num?)?.toInt() ?? 0,
      startGraceSeconds:       (d['startGraceSeconds']      as num?)?.toInt() ?? defaultStartGraceSeconds,
    );
  }

  /// Exactly 3 ascending values in 1..100, else the default 20/50/100
  /// (same check as the hub firmware).
  static List<int> _parseUgLevels(dynamic raw) {
    if (raw is List && raw.length == 3 && raw.every((e) => e is num)) {
      final v = raw.map((e) => (e as num).toInt()).toList();
      if (v[0] > 0 && v[0] < v[1] && v[1] < v[2] && v[2] <= 100) return v;
    }
    return defaultUgLevels;
  }
}
