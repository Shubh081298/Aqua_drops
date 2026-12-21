abstract final class AppConstants {

  // ── App ──────────────────────────────────────────────────────
  static const String appName    = 'Aqua Drops';
  static const String appVersion = '1.0.0';
  static const String appTagline = 'Smart Water. Smart Life.';

  // ── Assets ───────────────────────────────────────────────────
  static const String logoFull = 'assets/images/aqua_drops_full_logo.png';
  static const String logoIcon = 'assets/images/aqua_drops_favicon_borderless.png';

  // ── Firestore collections ─────────────────────────────────────
  static const String colUsers    = 'users';
  static const String colDevices  = 'devices';
  static const String colStatus   = 'status';
  static const String colConfig   = 'config';
  static const String colCommands = 'commands';
  static const String colHistory  = 'history';
  static const String colAlerts   = 'alerts';
  static const String colMotorLogs = 'motorLogs';
  static const String colDiscovery = 'discovery';   // devices/{id}/discovery/{nodeIdHex}
  static const String docCurrent   = 'current';
  static const String docSettings  = 'settings';
  static const String colFirmware  = 'firmware';    // firmware/latest — hub OTA release
  static const String docLatest    = 'latest';

  // ── Roles — 2 roles only ──────────────────────────────────────
  static const String roleSuperAdmin = 'super_admin';
  static const String roleOwner      = 'owner';

  // ── Status ────────────────────────────────────────────────────
  static const String statusActive   = 'active';
  static const String statusInactive = 'inactive';   // suspended by Super Admin
  static const String statusPending  = 'pending';    // self-registered, awaiting approval
  static const String statusRejected = 'rejected';

  // ── Operating modes ───────────────────────────────────────────
  static const String modeAuto       = 'auto';
  static const String modeManual     = 'manual';
  static const String modeStatusOnly = 'status_only';

  // ── Level validity ────────────────────────────────────────────
  static const String levelValid   = 'valid';
  static const String levelFault   = 'fault';
  static const String levelStale   = 'stale';
  static const String levelUnknown = 'unknown';

  // ── Motor states ──────────────────────────────────────────────
  static const String motorIdle      = 'idle';
  static const String motorRequested = 'requested';
  static const String motorRunning   = 'running';
  static const String motorStopping  = 'stopping';
  static const String motorCooldown  = 'cooldown';
  static const String motorFault     = 'fault';
  static const String motorUnknown   = 'unknown';

  // Motor mode strings (what hub reports in status doc)
  static const String motorModeAuto   = 'auto';
  static const String motorModeManual = 'manual';

  // ── Command types ─────────────────────────────────────────────
  static const String cmdMotorOn         = 'motor_on';
  static const String cmdMotorOff        = 'motor_off';
  static const String cmdReturnToAuto    = 'return_to_auto';
  static const String cmdScanStart       = 'scan_start';        // hub enters 30s discovery scan
  static const String cmdPairNode        = 'pair_node';         // hub sends PKT_PAIR_CMD to node

  // Water source (config sourceType). The UG floats belong to the UG tank
  // source only: UG monitoring is active only when sourceType is ug_tank.
  static const String sourceUgTank       = 'ug_tank';

  // Tank node radio signal (DeviceStatusModel.nodeSignal)
  static const String signalGood         = 'good';    // RSSI ≥ -90 dBm and SNR ≥ 5 dB
  static const String signalOk           = 'ok';      // RSSI ≥ -105 dBm and SNR ≥ 0 dB
  static const String signalWeak         = 'weak';    // below that: packets may drop
  static const String signalNone         = 'none';    // no node, or nothing heard for 60 s
  static const String cmdMotorFaultClear = 'motor_fault_clear'; // reset fault → idle
  static const String cmdOtaUpdate       = 'ota_update';        // hub installs firmware/latest (motor must be off)

  // ── Command status ────────────────────────────────────────────
  static const String cmdPending   = 'pending';
  static const String cmdSucceeded = 'succeeded';
  static const String cmdFailed    = 'failed';
  static const String cmdExpired   = 'expired';

  // ── Alert types ───────────────────────────────────────────────
  static const String alertCriticalLow    = 'critical_low_water';
  static const String alertMotorAutoStart = 'motor_auto_start';
  static const String alertTankFull       = 'tank_full';
  static const String alertDryRun         = 'dry_run_detected';
  static const String alertNodeOffline    = 'node_offline';
  static const String alertMotorOverload  = 'motor_overload';
  static const String alertMotorFault     = 'motor_fault';
  static const String alertUgTankEmpty    = 'ug_tank_empty';
  /// Hub fw 2.5.0: current flows while the hub relay is OFF (contactor stuck,
  /// or started at the starter by hand). The hub cannot stop the motor.
  static const String alertMotorRelayOff  = 'motor_running_relay_off';
  /// Hub fw 2.6.0 motor health. single_phase = phase lost, motor tripped.
  static const String alertSinglePhase     = 'single_phase';
  static const String alertImbalance       = 'current_imbalance';
  static const String alertCurrentDrift    = 'current_drift';
  static const String alertShortCycling    = 'short_cycling';

  /// Alert types that can be pushed to the phone (keys of users/{uid}.notifyTypes).
  /// motor_auto_start and tank_full are events, never pushed.
  static const List<String> pushAlertTypes = [
    alertCriticalLow, alertNodeOffline, alertMotorOverload, alertMotorFault,
    alertMotorRelayOff, alertDryRun, alertUgTankEmpty, alertSinglePhase,
    alertImbalance, alertCurrentDrift, alertShortCycling,
  ];

  // ── Motor health (status motorHealth) ─────────────────────────
  static const String healthGood    = 'good';
  static const String healthWatch   = 'watch';
  static const String healthService = 'service';
  static const String healthUnknown = 'unknown';

  /// Command: hub forgets the learned motor current and learns it again (fw 2.6.0+).
  static const String cmdBaselineReset = 'baseline_reset';
  static const String cmdLinkTestStart = 'link_test_start';   // hub fw 2.6.2: 60 s radio link check

  // devices/{id}/linkTest/current (hub writes, app reads)
  static const String colLinkTest      = 'linkTest';
  static const String docLinkTestCurrent = 'current';
  static const String linkIdle         = 'idle';
  static const String linkRunning      = 'running';
  static const String linkDone         = 'done';
  static const String linkRefused      = 'refused';

  // ── Alert status ──────────────────────────────────────────────
  static const String alertActive       = 'active';
  static const String alertAcknowledged = 'acknowledged';
  static const String alertResolved     = 'resolved';

  // ── Thresholds & defaults ─────────────────────────────────────
  static const int    defaultMinLevel        = 25;
  static const int    defaultMaxLevel        = 100;
  static const bool   defaultMotorEnabled    = true;
  static const int    defaultCooldownMin     = 10;
  static const int    staleThresholdMin      = 5;
  static const int    commandExpiryMin       = 2;

  // ── CT sensor ─────────────────────────────────────────────────
  static const double ctRunningThresholdAmps  = 0.5;
  static const double ctOverloadThresholdAmps = 10.0;
  static const double ctDisplayMaxAmps        = 15.0;

  // ── Level steps ───────────────────────────────────────────────
  static const List<int> levelSteps = [0, 25, 50, 75, 100];
}
