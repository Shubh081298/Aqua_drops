import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/repositories/auth_repository.dart';
import '../../auth/widgets/confirm_sign_out.dart';
import '../providers/user_device_provider.dart';
import '../widgets/tank_art_view.dart';
import '../../../models/device_status_model.dart';
import '../../../models/device_config_model.dart';
import '../../../app_colors.dart';
import '../../../theme/appearance_card.dart';
import '../../../l10n/language_card.dart';
import '../../../l10n/locale_controller.dart';
import '../../../models/firmware_release_model.dart';
import '../widgets/firmware_card.dart';
import '../widgets/link_check_card.dart';
import '../widgets/motor_health_card.dart';
import '../widgets/notifications_card.dart';
import '../../../app_constants.dart';
import 'history_screen.dart';
import '../providers/history_provider.dart';
import '../providers/water_usage.dart';
import '../../../models/history_entry_model.dart';
import 'alerts_screen.dart';
import '../providers/alerts_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/model_labels.dart';
import '../../../l10n/hub_text.dart';

// ─── Shared style ─────────────────────────────────────────────────────────────
const _kShadow = [
  BoxShadow(color: Color(0x0A172B4D), blurRadius: 12, offset: Offset(0, 4)),
  BoxShadow(color: Color(0x06172B4D), blurRadius:  4, offset: Offset(0, 1)),
];
Color get _kBg => AppColors.background;

// ─── Water source types ───────────────────────────────────────────────────────
class _SrcDef {
  const _SrcDef(this.id, this.label, this.icon, this.color);
  final String   id;
  final String   label;
  final IconData icon;
  final Color    color;
}

List<_SrcDef> get _kSrcDefs => <_SrcDef>[
  _SrcDef('open_well',     l10nNow.homeOpenWell,      Icons.water,                 Color(0xFF0EA5E9)),
  _SrcDef('ug_tank',       l10nNow.homeUgTank,        Icons.storage,               Color(0xFF64748B)),
  _SrcDef('borewell',      l10nNow.homeBorewell,       Icons.settings_backup_restore, Color(0xFF7C3AED)),
  _SrcDef('river',         l10nNow.homeRiver,          Icons.waves,                 Color(0xFF0284C7)),
  _SrcDef('municipal',     l10nNow.homeMunicipal,      Icons.location_city,         Color(0xFF059669)),
  _SrcDef('overhead_tank', l10nNow.settingsOverheadTank,  Icons.water_damage,          Color(0xFF0369A1)),
  _SrcDef('rainwater',     l10nNow.homeRainwater,      Icons.grain,                 Color(0xFF4338CA)),
  _SrcDef('custom',        l10nNow.homeCustom,         Icons.tune,                  Color(0xFF94A3B8)),
];

_SrcDef _srcDef(String id) =>
    _kSrcDefs.firstWhere((s) => s.id == id, orElse: () => _kSrcDefs.last);

String _fmtVol(int v) {
  if (v < 1000) return '$v';
  final s = v.toString();
  return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
}

// ═══════════════════════════════════════════════════════════════════════════════
// USER DASHBOARD
// ═══════════════════════════════════════════════════════════════════════════════
class UserDashboard extends ConsumerStatefulWidget {
  const UserDashboard({super.key, this.deviceId, this.deviceName, this.hubTabs});
  /// When provided, skips the userDeviceProvider lookup.
  final String? deviceId;
  final String? deviceName;
  /// Optional hub-switcher strip shown under the app bar (multi-hub owners).
  final PreferredSizeWidget? hubTabs;
  @override
  ConsumerState<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends ConsumerState<UserDashboard>
    with TickerProviderStateMixin {
  int     _currentTab       = 0;
  String? _activeCommandId;
  String? _activeCommandType;

  late final AnimationController _fillCtrl;
  late final Animation<double>   _fillAnim;
  late final AnimationController _waveCtrl;
  late final AnimationController _flowCtrl;
  Timer? _freshTimer;

  @override
  void initState() {
    super.initState();
    // Re-evaluate "online" (45 s heartbeat rule) even when no new data arrives.
    _freshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
    _fillCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 1600));
    _fillAnim = CurvedAnimation(parent: _fillCtrl, curve: Curves.easeOut);
    _fillCtrl.forward();
    _waveCtrl = AnimationController(vsync: this,
        duration: const Duration(seconds: 2))..repeat();
    _flowCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 900))..repeat();
  }

  @override
  void dispose() {
    _freshTimer?.cancel();
    _fillCtrl.dispose(); _waveCtrl.dispose(); _flowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // If launched with a specific device (from OwnerHomeScreen), skip lookup.
    if (widget.deviceId != null) {
      return _dashboardScaffold(widget.deviceId!, widget.deviceName ?? context.l10n.defaultHubName);
    }
    final deviceAsync = ref.watch(userDeviceProvider);
    return Scaffold(
      backgroundColor: _kBg,
      body: deviceAsync.when(
        loading: () => const _LoadingScaffold(),
        error:   (e, _) => _ErrorScaffold(message: e.toString()),
        data:    (device) => device == null
            ? _noDeviceScaffold()
            : _dashboardScaffold(device.deviceId, device.deviceName),
      ),
    );
  }

  // ── No device ─────────────────────────────────────────────────────────────
  Widget _noDeviceScaffold() => Scaffold(
    backgroundColor: _kBg,
    appBar: _buildAppBar(context.l10n.defaultHubName, null, false, 'open_well', ''),
    body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        children: [
      Container(padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle),
          child: Icon(Icons.water_drop_outlined, size: 56,
              color: AppColors.primary)),
      const SizedBox(height: 20),
      Text(context.l10n.homeNoDeviceAssigned,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
              color: AppColors.textPrimary)),
      const SizedBox(height: 8),
      Text(context.l10n.homeContactAdministrator,
          style: TextStyle(color: AppColors.textSecondary)),
    ])),
  );

  // ── Main scaffold ─────────────────────────────────────────────────────────
  String _hubName = '';

  Widget _dashboardScaffold(String deviceId, String deviceName) {
    _hubName = deviceName;
    final statusAsync = ref.watch(deviceStatusProvider(deviceId));
    final configAsync = ref.watch(deviceConfigProvider(deviceId));
    final config = configAsync.valueOrNull;
    final src    = _srcDef(config?.sourceType ?? 'open_well');

    return statusAsync.when(
      loading: () => Scaffold(backgroundColor: _kBg,
        appBar: _buildAppBar(deviceName, null, false, src.id, config?.sourceName ?? ''),
        body: Center(child: CircularProgressIndicator(
            color: AppColors.primary))),
      error: (e, _) => _ErrorScaffold(message: e.toString()),
      data: (status) {
        if (status == null) {
          return Scaffold(backgroundColor: _kBg,
            appBar: _buildAppBar(deviceName, 0, false, src.id, config?.sourceName ?? ''),
            body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
              Container(padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                      color: AppColors.textDisabled.withValues(alpha: 0.1),
                      shape: BoxShape.circle),
                  child: Icon(Icons.wifi_off_rounded, size: 48,
                      color: AppColors.textDisabled)),
              const SizedBox(height: 16),
              Text(context.l10n.homeWaitingFirstReading,
                  style: TextStyle(fontSize: 16, color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 6),
              Text(context.l10n.homeHubWillConnectOnce,
                  style: TextStyle(fontSize: 13, color: AppColors.textDisabled)),
            ])));
        }
        // Same rule as the Alerts tab: open alerts the owner has not
        // acknowledged. (The hub's own counter stays up while it is offline.)
        final alertCount = ref.watch(deviceAlertsProvider(deviceId))
                .valueOrNull
                ?.where((a) => !a.cleared && a.isActive)
                .length ??
            status.activeAlertCount;
        return Scaffold(
          backgroundColor: _kBg,
          appBar: _buildAppBar(deviceName, alertCount,
              status.isOnline, src.id, config?.sourceName ?? ''),
          body: IndexedStack(index: _currentTab, children: [
            _homeTab(deviceId, status, config),
            HistoryScreen(deviceId: deviceId),
            AlertsScreen(deviceId: deviceId),
            _settingsTab(deviceId),
          ]),
          bottomNavigationBar: _bottomNav(alertCount),
        );
      },
    );
  }

  // ── App bar with source icon ───────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(String title, int? alertCount, bool isOnline,
      String sourceType, String sourceName) {
    final src = _srcDef(sourceType);
    return AppBar(
      backgroundColor: AppColors.card,
      foregroundColor: AppColors.primary,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: AppColors.border)),
      automaticallyImplyLeading: false,
      titleSpacing: 14,
      bottom: widget.hubTabs,
      title: Row(children: [
        // Aqua Drops logo
        Image.asset('assets/images/aqua_drops_favicon_borderless.png',
            width: 36, height: 36, fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Icon(Icons.water_drop_rounded,
                size: 28, color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
          Text(title, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                  letterSpacing: ls(-0.2), height: 1.1)),
          Text(sourceType == 'custom' && sourceName.isNotEmpty
                  ? sourceName : src.label,
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500, height: 1.1)),
        ])),
        const SizedBox(width: 8),
        _OnlineBadge(isOnline: isOnline),
      ]),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout_outlined, size: 20),
          tooltip: context.l10n.signOut,
          onPressed: () async {
            if (!await confirmSignOut(context)) return;
            await ref.read(authRepositoryProvider).signOut();
            if (mounted) Navigator.pushReplacementNamed(context, '/login');
          }),
      ],
    );
  }

  // ── Home tab (responsive layout) ──────────────────────────────────────────
  Widget _homeTab(String deviceId, DeviceStatusModel status,
      DeviceConfigModel? config) {
    return LayoutBuilder(builder: (ctx, constraints) {
      final isWide = constraints.maxWidth >= 680;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          if (status.isStale) ...[
            _StaleBanner(isOnline: status.isOnline),
            const SizedBox(height: 12),
          ],

          // Responsive main content
          if (isWide)
            _wideLayout(deviceId, status, config)
          else
            _narrowLayout(deviceId, status, config),

          const SizedBox(height: 14),

          // Motor message (resting / starting / fault) and command feedback
          _MotorCard(deviceId: deviceId, status: status, onCommand: _sendCmd),
          if (_activeCommandId != null) ...[
            const SizedBox(height: 10),
            _CommandStatusBanner(
              deviceId:    deviceId,
              commandId:   _activeCommandId!,
              commandType: _activeCommandType ?? '',
              motorState:  status.motorState,
              onDismiss:   () => setState(() {
                _activeCommandId   = null;
                _activeCommandType = null;
              }),
            ),
          ],
          const SizedBox(height: 14),

          // Last 24 h: motor run time + peak current (tap opens History)
          _TodayTiles(deviceId: deviceId,
              onTap: () => setState(() => _currentTab = 1)),
          const SizedBox(height: 14),

          // Water filled / used today (estimated from the level history)
          _WaterTodayCard(deviceId: deviceId, config: config,
              onTap: () => setState(() => _currentTab = 1)),
          const SizedBox(height: 14),

          // Motor health (from the CT readings)
          MotorHealthCard(deviceId: deviceId, status: status),
        ]),
      );
    });
  }

  // Desktop: tank left, status + sensors right
  Widget _wideLayout(String deviceId, DeviceStatusModel status, DeviceConfigModel? config) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 340,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _WaterSystemPanel(
                hubName: _hubName,
                status: status, config: config,
                fillAnim: _fillAnim, waveCtrl: _waveCtrl, flowCtrl: _flowCtrl),
            const SizedBox(height: 10),
            _MotorQuickBar(deviceId: deviceId, status: status,
                config: config, onCommand: _sendCmd),
          ])),
      const SizedBox(width: 14),
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _statusGrid(status),
      ])),
    ]);
  }

  // Mobile: stacked
  Widget _narrowLayout(String deviceId, DeviceStatusModel status, DeviceConfigModel? config) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _WaterSystemPanel(hubName: _hubName, status: status, config: config,
          fillAnim: _fillAnim, waveCtrl: _waveCtrl, flowCtrl: _flowCtrl),
      const SizedBox(height: 10),
      _MotorQuickBar(deviceId: deviceId, status: status,
          config: config, onCommand: _sendCmd),
      const SizedBox(height: 14),
      _statusGrid(status),
    ]);
  }

  // 2×2 status cards
  Widget _statusGrid(DeviceStatusModel status) {
    return Column(children: [
      if (status.nodePaired == true) ...[
        _NodeSignalCard(status: status),
        const SizedBox(height: 10),
      ],
      _CompactStatusCard(
        icon: Icons.router_outlined,
        label: context.l10n.homeHub,
        value: status.isOnline ? context.l10n.online : context.l10n.offline,
        valueColor: status.isOnline ? AppColors.success : AppColors.textDisabled,
        subtitle: status.nodePaired == true
            ? context.l10n.homeNodeSignal(_signalLabel(status.nodeSignal)) : null,
        iconColor: status.isOnline ? AppColors.success : AppColors.textDisabled,
      ),
    ]);
  }

  // ── Settings tab ──────────────────────────────────────────────────────────
  final GlobalKey<_DeviceSettingsEditorState> _settingsKey = GlobalKey();

  Widget _settingsTab(String deviceId) {
    final configAsync = ref.watch(deviceConfigProvider(deviceId));
    return configAsync.when(
      loading: () => Center(child: CircularProgressIndicator(
          color: AppColors.primary)),
      error: (e, _) => Center(child: Text('$e',
          style: const TextStyle(color: AppColors.critical))),
      data: (config) => _DeviceSettingsEditor(
        key: _settingsKey,
        deviceId: deviceId,
        config: config,
        active: _currentTab == 3,
        onSignOut: () async {
          if (!await confirmSignOut(context)) return;
          await ref.read(authRepositoryProvider).signOut();
          if (mounted) Navigator.pushReplacementNamed(context, '/login');
        },
      ),
    );
  }

  // ── Bottom nav ────────────────────────────────────────────────────────────
  Widget _bottomNav(int alertCount) => NavigationBar(
    selectedIndex: _currentTab,
    onDestinationSelected: (i) async {
      if (_currentTab == 3 && i != 3) {
        final ok = await _settingsKey.currentState?.confirmLeave() ?? true;
        if (!ok || !mounted) return;
      }
      setState(() => _currentTab = i);
    },
    backgroundColor: AppColors.card,
    indicatorColor: AppColors.primary.withValues(alpha: 0.1),
    shadowColor: Colors.black12,
    elevation: 8,
    destinations: [
      NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded), label: context.l10n.navHome),
      NavigationDestination(
          icon: Icon(Icons.show_chart_rounded), label: context.l10n.navHistory),
      NavigationDestination(
        icon: Badge(isLabelVisible: alertCount > 0, label: Text('$alertCount'),
            child: const Icon(Icons.notifications_outlined)),
        label: context.l10n.navAlerts,
      ),
      NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded), label: context.l10n.navSettings),
    ],
  );


  // ── Helpers ───────────────────────────────────────────────────────────────
  Future<void> _sendCmd(String deviceId, String cmdType) async {
    try {
      final id = await sendMotorCommand(deviceId, cmdType);
      if (!mounted) return;
      setState(() {
        _activeCommandId   = id;
        _activeCommandType = cmdType;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.errorWithDetails('$e')), backgroundColor: AppColors.critical,
        behavior: SnackBarBehavior.floating));
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// WATER SYSTEM PANEL — overhead tank + animated pipes + motor + source
// ═══════════════════════════════════════════════════════════════════════════════
class _WaterSystemPanel extends StatelessWidget {
  const _WaterSystemPanel({
    required this.status,
    required this.config,
    required this.fillAnim,
    required this.waveCtrl,
    required this.flowCtrl,
    required this.hubName,
  });
  final String              hubName;
  final DeviceStatusModel   status;
  final DeviceConfigModel?  config;
  final Animation<double>   fillAnim;
  final AnimationController waveCtrl;
  final AnimationController flowCtrl;

  @override
  Widget build(BuildContext context) {
    final level      = status.waterLevelPercent;
    final isValid    = status.levelValidity == AppConstants.levelValid;
    // Stage (Empty/Low/Half/High/Full) is decided by which float is wet.
    final stage      = isValid ? config?.ohtStage(level) : null;
    final levelColor = !isValid
        ? AppColors.textDisabled
        : stage != null ? AppColors.forStage(stage) : AppColors.forLevel(level);
    final ugValid    = status.ugTankLevelValidity == AppConstants.levelValid;
    final ugStage    = ugValid
        ? config?.ugStage(status.ugTankLevelPercent) : null;
    final ugColor    = ugStage != null ? AppColors.forStage(ugStage) : null;
    final src        = _srcDef(config?.sourceType ?? 'open_well');
    final srcName    = (config?.sourceType == 'custom' &&
            (config?.sourceName ?? '').isNotEmpty)
        ? config!.sourceName : src.label;
    final isRunning  = status.motorConfirmedRunning;
    final motorColor = AppColors.forMotorState(status.motorState, isRunning);
    // Water is shown entering the tank ONLY when the Status Sensor is wet.
    // A stale / offline hub can't confirm that, so no animation then.
    final isOnline   = status.isOnline && !status.isStale;
    final flowing    = status.inletFlowDetected && isOnline;

    return _SaasCard(padding: EdgeInsets.zero, border: false, child: Column(children: [
      // ── Header strip ──────────────────────────────────────────
      Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.85)],
            begin: Alignment.centerLeft, end: Alignment.centerRight),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        ),
        child: Row(children: [
          Icon(src.icon, size: 13, color: Colors.white70),
          const SizedBox(width: 5),
          Text(context.l10n.homeWaterSystemHeader,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                  color: Colors.white70, letterSpacing: ls(1.0))),
          const Spacer(),
          if (status.lastSeenAt != null) ...[
            const Icon(Icons.access_time, size: 11, color: Colors.white60),
            const SizedBox(width: 3),
            Text(_fmtTime(status.lastSeenAt!),
                style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ],
        ]),
      ),

      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(children: [
          // ── Drawing on the left, status of each part on the right ─
          AnimatedBuilder(
            animation: Listenable.merge([fillAnim, waveCtrl, flowCtrl]),
            builder: (ctx, _) => WaterSystemScene(
                dimmed:           !isOnline,
                ohtInfo:          _TankInfoBlock.oht(status, config,
                    alignEnd: false, sensorWet: flowing),
                levelPercent:     level,
                isValid:          isValid,
                inletFlowing:     flowing,
                animValue:        fillAnim.value,
                flowPhase:        flowCtrl.value,
                levels:           config?.levelPercentages ?? const [25, 50, 75, 100],
                motorState:       status.motorState,
                confirmedRunning: isRunning,
                sourceType:       src.id,
                ugEnabled:        config?.ugActive == true,
                ohtCapacityLitres: config?.tankCapacityLitres ?? 0,
                ugCapacityLitres:  config?.ugTankCapacityLitres ?? 0,
                levelColor:       isValid ? levelColor : null,
                ugColor:          ugColor,
                ugLevels:         config?.ugLevelPercentages ??
                    DeviceConfigModel.defaultUgLevels,
                ugLevel:          status.ugTankLevelPercent,
                ugValid:          status.ugTankLevelValidity ==
                    AppConstants.levelValid,
                motorOnPercent:   config?.isAuto == true
                    ? config!.minLevelPercent : null,
                motorOffPercent:  config?.isAuto == true
                    ? config!.maxLevelPercent : null,
                motorInfo: Column(crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min, children: [
                  Text(src.id == 'borewell' ? context.l10n.homeSubmersiblePumpHeader : context.l10n.homeMotorPumpHeader,
                      style: TextStyle(
                          fontSize: 9, fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary, letterSpacing: ls(0.5))),
                  const SizedBox(height: 2),
                  Text(
                    isRunning ? context.l10n.homeRunning : _motorStaticLabel(status.motorState),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
                        color: motorColor)),
                ]),
                sourceInfo: (src.id == 'ug_tank' && config?.ugActive == true)
                    ? _TankInfoBlock.ug(status, config, alignEnd: false)
                    : Column(crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min, children: [
                  Text(srcName, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
                          // the custom colour is a pale grey: unreadable as text
                          color: src.id == 'custom'
                              ? AppColors.textPrimary : src.color)),
                  Text(context.l10n.settingsWaterSource, style: TextStyle(fontSize: 10,
                      color: AppColors.textSecondary)),
                  if (src.id == 'ug_tank') ...[
                    const SizedBox(height: 3),
                    Text(context.l10n.homeLevelMonitoringOff,
                        style: TextStyle(fontSize: 9,
                            color: AppColors.textDisabled)),
                  ],
                ]),
              ),
          ),
          const SizedBox(height: 10),
          // Hub name, exactly as the owner set it.
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.router_outlined, size: 15,
                color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(child: Text(hubName.isEmpty ? context.l10n.homeMyHub : hubName,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary))),
          ]),
        ]),
      ),
    ]));
  }

  String _fmtTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return l10nNow.justNow;
    if (diff.inMinutes < 60) return l10nNow.minutesAgo(diff.inMinutes);
    if (diff.inHours   < 24) return l10nNow.hoursAgo(diff.inHours);
    return l10nNow.daysAgo(diff.inDays);
  }

  String _motorStaticLabel(String s) => switch (s) {
    'idle'      => l10nNow.homeIdle,
    'requested' => l10nNow.homeMotorStarting,
    'running'   => l10nNow.homeMotorStarting,
    'stopping'  => l10nNow.homeMotorStoppingShort,
    'cooldown'  => l10nNow.homeCooldown,
    'fault'     => l10nNow.homeFault,
    _           => l10nNow.homeStandby,
  };
}

/// Small dot + word, used wherever a tank shows online / offline.
class _StatusMark extends StatelessWidget {
  const _StatusMark({required this.label, required this.color});
  final String label;
  final Color  color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(label, style: TextStyle(fontSize: 10,
          fontWeight: FontWeight.w700, color: color)),
    ]),
  );
}

({String label, Color color}) _ohtNodeState(DeviceStatusModel s) {
  if (s.nodePaired == false) {
    return (label: l10nNow.homeNoNode, color: AppColors.textDisabled);
  }
  if (s.isStale) return (label: l10nNow.unknown, color: AppColors.textDisabled);
  if (s.levelValidity == AppConstants.levelValid) {
    return (label: l10nNow.online, color: AppColors.success);
  }
  if (s.levelValidity == 'fault') {
    return (label: l10nNow.homeFloatFault, color: AppColors.warning);
  }
  return (label: l10nNow.offline, color: AppColors.critical);
}

({String label, Color color}) _ugNodeState(DeviceStatusModel s) {
  if (s.isStale) return (label: l10nNow.unknown, color: AppColors.textDisabled);
  if (s.ugTankLevelValidity == AppConstants.levelValid) {
    return (label: l10nNow.online, color: AppColors.success);
  }
  if (s.ugTankLevelValidity == 'fault') {
    return (label: l10nNow.homeFloatFault, color: AppColors.warning);
  }
  return (label: l10nNow.offline, color: AppColors.critical);
}

/// Info block for one tank: name, online mark, level, size, floats.
/// Stacked top to bottom; [alignEnd] right-aligns it (used top right).
class _TankInfoBlock extends StatelessWidget {
  const _TankInfoBlock({
    required this.title,
    required this.state,
    required this.valid,
    required this.percent,
    required this.stageLabel,
    required this.color,
    required this.capacityLitres,
    required this.validity,
    required this.alignEnd,
    this.sensorWet,
  });

  factory _TankInfoBlock.oht(DeviceStatusModel s, DeviceConfigModel? c,
      {required bool alignEnd, bool? sensorWet}) {
    final valid = s.levelValidity == AppConstants.levelValid;
    final stage = valid ? c?.ohtStage(s.waterLevelPercent) : null;
    return _TankInfoBlock(
      title: l10nNow.homeOverheadTankHeader,
      state: _ohtNodeState(s),
      valid: valid,
      percent: s.waterLevelPercent,
      stageLabel: stage?.text(l10nNow),
      color: !valid ? AppColors.textDisabled
          : stage != null ? AppColors.forStage(stage)
          : AppColors.forLevel(s.waterLevelPercent),
      capacityLitres: c?.tankCapacityLitres ?? 0,
      validity: s.levelValidity,
      alignEnd: alignEnd,
      sensorWet: sensorWet,
    );
  }

  factory _TankInfoBlock.ug(DeviceStatusModel s, DeviceConfigModel? c,
      {required bool alignEnd}) {
    final valid = s.ugTankLevelValidity == AppConstants.levelValid;
    final stage = valid ? c?.ugStage(s.ugTankLevelPercent) : null;
    return _TankInfoBlock(
      title: l10nNow.homeUgTankHeader,
      state: _ugNodeState(s),
      valid: valid,
      percent: s.ugTankLevelPercent,
      stageLabel: stage?.text(l10nNow),
      color: stage != null
          ? AppColors.forStage(stage) : AppColors.textDisabled,
      capacityLitres: c?.ugTankCapacityLitres ?? 0,
      validity: s.ugTankLevelValidity,
      alignEnd: alignEnd,
    );
  }

  final String title;
  final ({String label, Color color}) state;
  final bool    valid;
  final int     percent;
  final String? stageLabel;
  final Color   color;
  final int     capacityLitres;
  final String  validity;
  final bool    alignEnd;
  final bool?   sensorWet;   // status sensor at the inlet (roof tank only)

  @override
  Widget build(BuildContext context) {
    final ok  = validity == AppConstants.levelValid;
    final bad = validity == 'fault';
    final fc  = ok ? AppColors.success
        : bad ? AppColors.critical : AppColors.textDisabled;
    final vol = capacityLitres <= 0
        ? null
        : valid
            ? '${_fmtVol((capacityLitres * percent / 100).round())}'
              ' / ${_fmtVol(capacityLitres)} L'
            : '${_fmtVol(capacityLitres)} L';
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final main  = alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start;

    Widget line(List<Widget> kids) =>
        Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: main,
            children: kids);

    return Column(crossAxisAlignment: cross, mainAxisSize: MainAxisSize.min,
        children: [
      Text(title, style: TextStyle(fontSize: 10,
          fontWeight: FontWeight.w800, color: AppColors.textSecondary,
          letterSpacing: ls(0.8))),
      const SizedBox(height: 5),
      _StatusMark(label: state.label, color: state.color),
      const SizedBox(height: 5),
      if (valid) ...[
        line([
          Text('$percent%', style: TextStyle(fontSize: 26,
              fontWeight: FontWeight.w900, color: color, height: 1.0,
              letterSpacing: ls(-1))),
          if (stageLabel != null) ...[
            const SizedBox(width: 6),
            Text(stageLabel!, style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w800, color: color)),
          ],
        ]),
        const SizedBox(height: 3),
      ],
      if (vol != null)
        Text(vol, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
      const SizedBox(height: 4),
      line([
        Icon(ok ? Icons.check_circle : bad ? Icons.error : Icons.help_outline,
            size: 14, color: fc),
        const SizedBox(width: 4),
        Text(context.l10n.homeFloatsState(ok ? 'ok' : bad ? 'wrong' : 'none'),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                color: fc)),
      ]),
      if (sensorWet != null) ...[
        const SizedBox(height: 4),
        Text(context.l10n.tankArtStatusSensor(sensorWet! ? 'wet' : 'dry'),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                color: sensorWet!
                    ? AppColors.success : AppColors.textSecondary)),
      ],
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// COMMAND STATUS BANNER
// ═══════════════════════════════════════════════════════════════════════════════
class _CommandStatusBanner extends ConsumerStatefulWidget {
  const _CommandStatusBanner({
    required this.deviceId,
    required this.commandId,
    required this.commandType,
    required this.onDismiss,
    this.motorState = '',
  });
  final String   deviceId;
  final String   commandId;
  final String   commandType;
  final String   motorState;
  final VoidCallback onDismiss;

  @override
  ConsumerState<_CommandStatusBanner> createState() =>
      _CommandStatusBannerState();
}

class _CommandStatusBannerState extends ConsumerState<_CommandStatusBanner> {
  bool _autoDismissed = false;

  static Map<String, String> get _cmdLabels => {
    AppConstants.cmdMotorOn:      l10nNow.homeMotorStart,
    AppConstants.cmdMotorOff:     l10nNow.homeMotorStop,
    AppConstants.cmdReturnToAuto: l10nNow.homeReturnAuto,
    AppConstants.cmdMotorFaultClear: l10nNow.homeMotorClearFault,
  };

  /// Why a command failed: the hub's own message if it sent one, otherwise
  /// derived from the current motor state.
  String? _failReason(Map<String, dynamic> data) {
    final msg = data['resultMessage'];
    if (msg is String && msg.trim().isNotEmpty) {
      return msg.trim().replaceAll(' — ', ' · ');
    }
    if (widget.commandType == AppConstants.cmdMotorOn) {
      return switch (widget.motorState) {
        AppConstants.motorCooldown => context.l10n.homeCoolingDown,
        AppConstants.motorFault    => context.l10n.homeMotorFault,
        AppConstants.motorStopping => context.l10n.homeMotorStopping,
        _                          => null,
      };
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(commandStatusProvider(
        (deviceId: widget.deviceId, commandId: widget.commandId)));

    return async.when(
      loading: () => _banner(
        icon: Icons.hourglass_top_rounded,
        label: context.l10n.homeCmdSending(_cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric),
        color: AppColors.primary,
        showDismiss: false,
      ),
      error: (err, st) => _banner(
        icon: Icons.error_outline_rounded,
        label: context.l10n.homeCommandFailedSend,
        color: AppColors.critical,
        showDismiss: true,
      ),
      data: (data) {
        if (data == null) {
          return _banner(
            icon: Icons.hourglass_top_rounded,
            label: context.l10n.homeCmdSending(_cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric),
            color: AppColors.primary,
            showDismiss: false,
          );
        }
        final status = data['status'] as String? ?? AppConstants.cmdPending;
        switch (status) {
          case AppConstants.cmdPending:
            return _banner(
              icon: Icons.hourglass_bottom_rounded,
              label: context.l10n.homeCmdPending(_cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric),
              color: AppColors.primary,
              showDismiss: false,
            );
          case AppConstants.cmdSucceeded:
            if (!_autoDismissed) {
              _autoDismissed = true;
              Future.delayed(const Duration(seconds: 3), () {
                if (mounted) widget.onDismiss();
              });
            }
            return _banner(
              icon: Icons.check_circle_outline_rounded,
              label: context.l10n.homeCmdDone(_cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric),
              color: AppColors.success,
              showDismiss: true,
            );
          case AppConstants.cmdFailed:
            return _banner(
              icon: Icons.cancel_outlined,
              label: context.l10n.homeCmdFailed(
                  _cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric,
                  _failReason(data) != null ? ': ${_failReason(data)}' : ''),
              color: AppColors.critical,
              showDismiss: true,
            );
          case AppConstants.cmdExpired:
            return _banner(
              icon: Icons.timer_off_outlined,
              label: context.l10n.homeCmdExpired(_cmdLabels[widget.commandType] ?? context.l10n.homeCmdGeneric),
              color: AppColors.warning,
              showDismiss: true,
            );
          default:
            return const SizedBox.shrink();
        }
      },
    );
  }

  Widget _banner({
    required IconData icon,
    required String   label,
    required Color    color,
    required bool     showDismiss,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: color))),
        if (showDismiss)
          GestureDetector(
            onTap: widget.onDismiss,
            child: Icon(Icons.close_rounded, size: 15,
                color: color.withValues(alpha: 0.6)),
          ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// TODAY'S STATS CARD
// ═══════════════════════════════════════════════════════════════════════════════
class _WaterTodayCard extends ConsumerWidget {
  const _WaterTodayCard({required this.deviceId, this.config, this.onTap});
  final String             deviceId;
  final DeviceConfigModel? config;
  final VoidCallback?      onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(deviceHistoryProvider(
        (deviceId: deviceId, range: HistoryRange.h24))).valueOrNull;
    final u   = rows == null ? null : computeWaterUsage(rows);
    final cap = config?.tankCapacityLitres ?? 0;
    final has = u != null && u.hasData;

    String vol(int pct) => cap > 0
        ? _fmtVol(WaterUsage.litres(pct, cap)) : '$pct';
    final unit = cap > 0 ? 'L' : '%';

    Widget stat(String label, String value, String? u2, Color color) =>
      Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: value, style: TextStyle(fontSize: 20,
              fontWeight: FontWeight.w900, height: 1.1, color: color)),
          if (u2 != null)
            TextSpan(text: ' $u2', style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
        ])),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11,
            color: AppColors.textSecondary)),
      ]));

    Widget vDiv() => Container(width: 1, height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: AppColors.border);

    return GestureDetector(
      onTap: onTap,
      child: _SaasCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(Icons.water_drop_outlined, size: 14,
                color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(context.l10n.homeMotorWaterTodayHeader, style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
                color: AppColors.textSecondary)),
            const Spacer(),
            Text(context.l10n.homeMotorLast24H, style: TextStyle(fontSize: 10,
                color: AppColors.textDisabled)),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            stat(context.l10n.homeMotorFilled, has ? '+${vol(u!.filledPct)}' : '\u2014',
                has ? unit : null, AppColors.success),
            vDiv(),
            stat(context.l10n.homeMotorUsed, has ? vol(u!.usedPct) : '\u2014',
                has ? unit : null, AppColors.secondary),
            vDiv(),
            stat(context.l10n.homeMotorLevelRange,
                has ? '${u!.minLevel}\u2013${u!.maxLevel}' : '\u2014',
                has ? '%' : null, AppColors.textPrimary),
          ]),
          const SizedBox(height: 6),
          Text(cap > 0
                  ? context.l10n.homeMotorWaterEstimate('$cap')
                  : context.l10n.homeMotorWaterEstimateNoSize,
              style: TextStyle(fontSize: 10, height: 1.3,
                  color: AppColors.textDisabled)),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// COMPACT STATUS CARD (right column)
// ═══════════════════════════════════════════════════════════════════════════════
class _CompactStatusCard extends StatelessWidget {
  const _CompactStatusCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.iconColor,
    this.subtitle,
  });
  final IconData icon;
  final String   label;
  final String   value;
  final Color    valueColor;
  final Color    iconColor;
  final String?  subtitle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(width: 1.2, color: AppColors.outline),
        boxShadow: _kShadow),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: iconColor),
      ),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
        Text(label, style: TextStyle(fontSize: 10,
            fontWeight: FontWeight.w600, color: AppColors.textSecondary,
            letterSpacing: ls(0.4))),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
            color: valueColor), overflow: TextOverflow.ellipsis),
        if (subtitle != null)
          Text(subtitle!, style: TextStyle(fontSize: 10,
              color: AppColors.textSecondary), overflow: TextOverflow.ellipsis),
      ])),
    ]),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
// MOTOR MODE CARD — plain-language status + Auto / Manual explanation.
// (START / STOP and the motor state live in the quick bar under the tank.)
// ═══════════════════════════════════════════════════════════════════════════════
class _MotorCard extends StatelessWidget {
  const _MotorCard({
    required this.deviceId,
    required this.status,
    required this.onCommand,
  });
  final String          deviceId;
  final DeviceStatusModel status;
  final Future<void> Function(String, String) onCommand;

  @override
  Widget build(BuildContext context) {
    final state  = status.motorState;
    final starting = state == AppConstants.motorRequested ||
        (state == AppConstants.motorRunning && !status.motorConfirmedRunning);

    // Only shown when something needs explaining. Mode (Auto / Manual) is
    // shown on the motor card and changed in Settings.
    if (state != AppConstants.motorCooldown && !starting &&
        state != AppConstants.motorStopping &&
        state != AppConstants.motorFault) {
      return const SizedBox.shrink();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (state == AppConstants.motorCooldown)
        _InfoBox(
          icon: Icons.ac_unit_rounded, color: AppColors.info,
          title: context.l10n.homeMotorMotorResting,
          note: context.l10n.homeMotorAfterEveryRunMotor,
          child: _CooldownText(
              since: status.motorStateSince, seconds: status.cooldownSeconds),
        ),
      if (starting)
        _InfoBox(
          icon: Icons.hourglass_top_rounded, color: AppColors.warning,
          title: context.l10n.homeMotorMotorStarting,
          note: context.l10n.homeMotorWaitingMotorDrawCurrent,
        ),
      if (state == AppConstants.motorStopping)
        _InfoBox(
          icon: Icons.stop_circle_outlined, color: AppColors.warning,
          title: context.l10n.homeMotorMotorStopping,
          note: context.l10n.homeMotorWillRestShortTime,
        ),
      if (state == AppConstants.motorFault) ...[
        _InfoBox(
          icon: Icons.error_outline_rounded, color: AppColors.critical,
          title: context.l10n.homeMotorMotorFault,
          note: (status.faultReason ?? '').isNotEmpty
              ? localizeHubText(context.l10n, status.faultReason!)
              : context.l10n.homeMotorHubStoppedMotorKeep,
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.critical,
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10))),
          onPressed: () => onCommand(deviceId, AppConstants.cmdMotorFaultClear),
          icon: const Icon(Icons.build_circle_outlined, size: 17),
          label: Text(context.l10n.homeMotorClearFault,
              style: TextStyle(fontWeight: FontWeight.w700))),
      ],
    ]);
  }
}

String _fmtRun(Duration d) {
  return fmtDuration(d);
}

/// Small tinted message box (title + optional live child + note).
class _InfoBox extends StatelessWidget {
  const _InfoBox({
    required this.icon, required this.color,
    required this.title, this.child, this.note,
  });
  final IconData icon;
  final Color    color;
  final String   title;
  final Widget?  child;
  final String?  note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.30)),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 10),
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 14,
            fontWeight: FontWeight.w800, color: color)),
        if (child != null) ...[const SizedBox(height: 3), child!],
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note!, style: TextStyle(fontSize: 12, height: 1.4,
              color: AppColors.textSecondary)),
        ],
      ])),
    ]),
  );
}

class _CmdButton extends StatelessWidget {
  const _CmdButton({
    required this.label, required this.icon,
    required this.color, required this.enabled,
    required this.onTap, this.outline = false,
  });
  final String   label;
  final IconData icon;
  final Color    color;
  final bool     enabled;
  final bool     outline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (outline) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: enabled ? color : color.withValues(alpha: 0.3)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        onPressed: enabled ? onTap : null,
        icon: Icon(icon, size: 17), label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w700)));
    }
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: enabled ? color : color.withValues(alpha: 0.3),
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      onPressed: enabled ? onTap : null,
      icon: Icon(icon, size: 17), label: Text(label,
          style: const TextStyle(fontWeight: FontWeight.w700)));
  }
}

// ── Fill timer: water reached the tank + live "filling for" timer ─────────────
// Fields come from hub fw 2.7.0+: inletWetSince, fillMinutesPerPercent.
// The caller shows this only while the motor runs and inletWetSince != null.
class _FillTimer extends StatefulWidget {
  const _FillTimer({required this.status, required this.maxLevel});
  final DeviceStatusModel status;
  final int               maxLevel;
  @override
  State<_FillTimer> createState() => _FillTimerState();
}

class _FillTimerState extends State<_FillTimer> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final st  = widget.status;
    final wet = st.inletWetSince;
    if (wet == null) return const SizedBox.shrink();
    final l = context.l10n;

    var filling = DateTime.now().difference(wet);
    if (filling.isNegative) filling = Duration.zero;

    // Motor start -> water at the inlet. Only when both times are known.
    final started = st.motorRunningSince;
    final arrival = started == null ? null : wet.difference(started);

    // Estimate = learned minutes per % x % still to fill.
    final perPct = st.fillMinutesPerPercent;
    final toFill = widget.maxLevel - st.waterLevelPercent;
    final minLeft = (perPct != null && perPct > 0 && toFill > 0)
        ? (perPct * toFill).ceil() : null;

    final color = AppColors.info;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.water_drop_rounded, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.fillFilling(fmtDuration(filling)),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                  color: color)),
          if (arrival != null && !arrival.isNegative)
            Text(l.fillWaterReached(fmtDuration(arrival)),
                style: TextStyle(fontSize: 12, height: 1.4,
                    color: AppColors.textSecondary)),
          if (minLeft != null)
            Text(l.fillTimeLeft('$minLeft'),
                style: TextStyle(fontSize: 12, height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary)),
        ])),
      ]),
    );
  }
}

// ── Cooldown countdown (needs hub fields motorStateSince + cooldownSeconds) ───
class _CooldownText extends StatefulWidget {
  const _CooldownText({required this.since, required this.seconds});
  final DateTime? since;
  final int?      seconds;
  @override
  State<_CooldownText> createState() => _CooldownTextState();
}

class _CooldownTextState extends State<_CooldownText> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    String text = context.l10n.homeMotorReadyStartAgainShortly;
    if (widget.since != null && widget.seconds != null) {
      final left = widget.seconds! -
          DateTime.now().difference(widget.since!).inSeconds;
      if (left > 0) {
        text = context.l10n.homeMotorReadyIn(
            '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}');
      }
    }
    return Text(text, style: TextStyle(
        fontSize: 15, fontWeight: FontWeight.w800,
        color: AppColors.textPrimary));
  }
}

// ── Tank node: scan + pair ────────────────────────────────────────────────────
class _NodeCard extends ConsumerStatefulWidget {
  const _NodeCard({required this.deviceId});
  final String deviceId;
  @override
  ConsumerState<_NodeCard> createState() => _NodeCardState();
}

class _NodeCardState extends ConsumerState<_NodeCard> {
  bool    _busy = false;
  String? _pairingId;

  CollectionReference<Map<String, dynamic>> get _cmds => FirebaseFirestore
      .instance.collection(AppConstants.colDevices)
      .doc(widget.deviceId).collection(AppConstants.colCommands);

  void _toast(String m, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(m), behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppColors.critical : AppColors.primary));
  }

  /// Sends a command and waits (max 20 s) for the hub's answer.
  Future<void> _run(String type, {String? nodeId}) async {
    final l = context.l10n;
    setState(() { _busy = true; _pairingId = nodeId; });
    try {
      final ref = await _cmds.add({
        'commandType': type,
        'nodeId': ?nodeId,
        'requestedBy': FirebaseAuth.instance.currentUser?.uid ?? 'unknown',
        'status':      AppConstants.cmdPending,
        'createdAt':   FieldValue.serverTimestamp(),
        'expiresAt':   Timestamp.fromDate(DateTime.now().add(
            const Duration(minutes: AppConstants.commandExpiryMin))),
      });
      final done = await ref.snapshots()
          .firstWhere((d) => (d.data()?['status'] ?? 'pending') != 'pending')
          .timeout(const Duration(seconds: 20));
      final ok  = done.data()?['status'] == AppConstants.cmdSucceeded;
      final msg = (done.data()?['resultMessage'] as String?) ?? '';
      if (type == AppConstants.cmdScanStart) {
        _toast(ok ? l.homeMotorScanningTankNodes
                  : l.homeMotorScanFailed(msg.isEmpty ? '' : ': $msg'), error: !ok);
      } else {
        _toast(ok ? l.homeMotorNodePaired
                  : l.homeMotorPairingFailed(msg.isEmpty ? '' : ': $msg'), error: !ok);
      }
    } on TimeoutException {
      _toast(l.hubDidNotAnswer, error: true);
    } catch (e) {
      _toast(l.couldNotSend('$e'), error: true);
    } finally {
      if (mounted) setState(() { _busy = false; _pairingId = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final status  = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final online  = status?.isOnline ?? false;
    final scanning = status?.scanActive ?? false;
    final paired   = status?.nodePaired;

    return _SaasCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.sensors_outlined, size: 14, color: AppColors.textSecondary),
        SizedBox(width: 6),
        Text(context.l10n.nodeTankNodeHeader, style: TextStyle(fontSize: 11,
            fontWeight: FontWeight.w700, color: AppColors.textSecondary,
            letterSpacing: ls(1.0))),
      ]),
      const SizedBox(height: 10),
      Divider(height: 1, color: AppColors.border),
      const SizedBox(height: 12),
      Row(children: [
        Icon(paired == true ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: paired == true ? AppColors.success : AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(child: Text(
            paired == true ? context.l10n.nodeTankNodePaired
                : paired == false ? context.l10n.nodeNoTankNodePaired
                : context.l10n.nodeNodeStatusUnknown,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                color: AppColors.textPrimary))),
      ]),
      if (paired == true && status != null) ...[
        const SizedBox(height: 8),
        _SignalRow(status: status),
      ],
      const SizedBox(height: 12),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: BorderSide(color: AppColors.border),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10))),
        onPressed: (!online || _busy || scanning)
            ? null : () => _run(AppConstants.cmdScanStart),
        icon: const Icon(Icons.radar_outlined, size: 18),
        label: Text(paired == true ? context.l10n.nodeScanNewNode : context.l10n.nodeScanNodes,
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      if (!online) ...[
        const SizedBox(height: 6),
        Text(context.l10n.nodeHubMustOnlineScan,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
      if (scanning) ...[
        const SizedBox(height: 10),
        LinearProgressIndicator(minHeight: 4,
            color: AppColors.secondary, backgroundColor: AppColors.border),
        const SizedBox(height: 6),
        Text(context.l10n.nodeScanningAbout30S,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
      ..._foundList(),
    ]));
  }

  /// Nodes the hub heard in the last 2 minutes (never the paired one).
  List<Widget> _foundList() {
    final nodes = ref.watch(pairableNodesProvider(widget.deviceId)).valueOrNull
        ?? const <DiscoveredNode>[];
    if (nodes.isEmpty) return const [];
    return [
      const SizedBox(height: 14),
      Text(context.l10n.nodeNodesFound,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
              color: AppColors.primary)),
      const SizedBox(height: 8),
      for (final n in nodes) _foundTile(n),
    ];
  }

  /// One tank node per hub: pairing another one replaces the current node.
  Future<void> _pairTapped(String newId) async {
    final status = ref.read(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final oldId = ref.read(userDevicesProvider).valueOrNull
        ?.where((d) => d.deviceId == widget.deviceId)
        .map((d) => d.pairedNodeId).firstOrNull;
    if (oldId != null || status?.nodePaired == true) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.l10n.nodeReplaceTankNode),
          content: Text(context.l10n.nodeReplaceConfirmBody(
              oldId ?? context.l10n.nodeCurrentlyPaired, newId)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: Text(context.l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true),
                child: Text(context.l10n.nodeReplace)),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    _run(AppConstants.cmdPairNode, nodeId: newId);
  }

  Widget _foundTile(DiscoveredNode n) {
    final id   = n.nodeId;
    final rssi = n.rssi;
    final busyHere = _busy && _pairingId == id;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(width: 1.2, color: AppColors.outline)),
      child: Row(children: [
        Icon(Icons.memory_outlined, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Text(context.l10n.nodeIdLabel(id), style: TextStyle(fontSize: 14,
              fontWeight: FontWeight.w800, color: AppColors.textPrimary,
              fontFamily: 'monospace')),
          Text(rssi == null ? context.l10n.nodeSignalUnknown : context.l10n.nodeSignalDbm('$rssi'),
              style: TextStyle(fontSize: 12,
                  color: AppColors.textSecondary)),
        ])),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10))),
          onPressed: (_busy || id.isEmpty)
              ? null : () => _pairTapped(id),
          child: busyHere
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : Text(context.l10n.nodePair, style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SHARED COMPONENTS
// ═══════════════════════════════════════════════════════════════════════════════
// ── Node signal (rating comes from DeviceStatusModel.nodeSignal) ─────────────
String _signalLabel(String sig) => switch (sig) {
  AppConstants.signalGood => l10nNow.nodeGood,
  AppConstants.signalOk   => l10nNow.ok,
  AppConstants.signalWeak => l10nNow.nodeWeak,
  _                       => l10nNow.nodeNoSignal,
};

Color _signalColor(String sig) => switch (sig) {
  AppConstants.signalGood => AppColors.success,
  AppConstants.signalOk   => AppColors.warning,
  AppConstants.signalWeak => AppColors.critical,
  _                       => AppColors.textDisabled,
};

IconData _signalIcon(String sig) => switch (sig) {
  AppConstants.signalGood => Icons.signal_cellular_alt_rounded,
  AppConstants.signalOk   => Icons.signal_cellular_alt_2_bar_rounded,
  AppConstants.signalWeak => Icons.signal_cellular_alt_1_bar_rounded,
  _                       => Icons.signal_cellular_off_rounded,
};

/// Icon, rating word and the dBm / SNR numbers. Numbers are hidden when
/// there is no signal (the last values would be out of date).
class _SignalRow extends StatelessWidget {
  const _SignalRow({required this.status});
  final DeviceStatusModel status;

  @override
  Widget build(BuildContext context) {
    final sig   = status.nodeSignal;
    final color = _signalColor(sig);
    final none  = sig == AppConstants.signalNone;
    final nums  = <String>[
      if (!none && status.rssi != null) '${status.rssi} dBm',
      if (!none && status.nodeSnr != null)
        context.l10n.nodeSnr(status.nodeSnr!
            .toStringAsFixed(status.nodeSnr! % 1 == 0 ? 0 : 1)),
    ];
    return Row(children: [
      Icon(_signalIcon(sig), size: 20, color: color),
      const SizedBox(width: 8),
      Text(_signalLabel(sig), style: TextStyle(fontSize: 14,
          fontWeight: FontWeight.w800, color: color)),
      if (nums.isNotEmpty) ...[
        const SizedBox(width: 10),
        Flexible(child: Text(nums.join('  \u00b7  '), maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
      ],
    ]);
  }
}

class _NodeSignalCard extends StatelessWidget {
  const _NodeSignalCard({required this.status});
  final DeviceStatusModel status;
  @override
  Widget build(BuildContext context) => _SaasCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.l10n.nodeTankNodeSignalHeader, style: TextStyle(fontSize: 10,
          fontWeight: FontWeight.w700, letterSpacing: ls(0.8),
          color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      _SignalRow(status: status),
    ]),
  );
}

class _SaasCard extends StatelessWidget {
  const _SaasCard({required this.child, this.padding, this.border = true});
  final bool border;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: AppColors.card,
        borderRadius: BorderRadius.circular(16), boxShadow: _kShadow,
        border: border
            ? Border.all(width: 1.2, color: AppColors.outline) : null),
    padding: padding ?? const EdgeInsets.all(16),
    // ListTile / Switch ripples paint on the nearest Material; without one
    // here they would be hidden under this Container's white fill.
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _OnlineBadge extends StatelessWidget {
  const _OnlineBadge({required this.isOnline});
  final bool isOnline;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: (isOnline ? AppColors.success : AppColors.critical)
          .withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
          color: isOnline ? AppColors.success : AppColors.critical)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7,
          decoration: BoxDecoration(
              color: isOnline ? AppColors.success : AppColors.critical,
              shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(isOnline ? context.l10n.online : context.l10n.offline,
          style: TextStyle(fontSize: 11,
              color: isOnline ? AppColors.success : AppColors.critical,
              fontWeight: FontWeight.w700)),
    ]),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
// MOTOR QUICK BAR — one-tap motor button right under the tank scene.
//   Auto mode   → shows "Auto" with a lock; the button cannot be pressed.
//   Manual mode → Start / Stop button; every press asks Yes / No first.
// Uses the same commands as the Motor Control card (nothing new is sent).
// ═══════════════════════════════════════════════════════════════════════════════
class _MotorQuickBar extends StatefulWidget {
  const _MotorQuickBar({
    required this.deviceId,
    required this.status,
    required this.config,
    required this.onCommand,
  });
  final String deviceId;
  final DeviceStatusModel status;
  final DeviceConfigModel? config;
  final Future<void> Function(String, String) onCommand;

  @override
  State<_MotorQuickBar> createState() => _MotorQuickBarState();
}

class _MotorQuickBarState extends State<_MotorQuickBar>
    with SingleTickerProviderStateMixin {
  // Slow pulse for the red STOP button while the motor is on.
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _syncPulse(bool running) {
    if (running && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!running && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status, config = widget.config;
    final state     = status.motorState;
    final confirmed = status.motorConfirmedRunning;
    final isAuto    = status.motorMode == AppConstants.motorModeAuto;
    final running   = state == AppConstants.motorRunning ||
        state == AppConstants.motorRequested;
    _syncPulse(running);

    final stateColor = AppColors.forMotorState(state, confirmed);
    final stateLabel = switch (state) {
      AppConstants.motorIdle      => context.l10n.homeMotorMotorIdle,
      AppConstants.motorRequested => context.l10n.homeMotorStarting,
      AppConstants.motorRunning   => confirmed ? context.l10n.homeMotorMotorRunning : context.l10n.homeMotorStarting,
      AppConstants.motorStopping  => context.l10n.homeMotorStoppingShort,
      AppConstants.motorCooldown  => context.l10n.homeMotorRestingState,
      AppConstants.motorFault     => context.l10n.homeMotorMotorFault,
      _                           => context.l10n.unknown,
    };

    // Why the buttons are locked (null = usable).
    final String? lockReason;
    if (config != null && !config.motorEnabled) {
      lockReason = context.l10n.homeMotorMotorControlOffSettings;
    } else if (status.isStale) {
      lockReason = context.l10n.hubIsOffline;
    } else if (isAuto) {
      lockReason = context.l10n.homeMotorAutoModeLevelBased;
    } else {
      lockReason = switch (state) {
        AppConstants.motorStopping => context.l10n.homeMotorStoppingPleaseWait,
        AppConstants.motorCooldown => context.l10n.homeMotorRestingReadyStartSoon,
        AppConstants.motorFault    => context.l10n.homeMotorFaultSeeMessageBelow,
        _                          => null,
      };
    }
    final locked = lockReason != null;
    final canStart = !locked && !running;
    final canStop  = !locked && running;

    // Motor current (single phase, or the highest of three phases).
    final three = status.motorPhases == 3 && status.ctAmps.length >= 3;
    final amps  = three
        ? status.ctAmps.take(3).reduce((a, b) => a > b ? a : b)
        : status.motorCurrentAmps;
    final over  = amps != null && amps >= AppConstants.ctOverloadThresholdAmps;
    final ampColor = amps == null
        ? AppColors.textDisabled : AppColors.forCurrent(amps);
    final String ampMsg;
    if (amps == null)                      { ampMsg = context.l10n.homeMotorWaitingCurrentSensor; }
    else if (over)                         { ampMsg = context.l10n.homeMotorHighCurrentMotorOverloaded; }
    else if (status.motorConfirmedRunning) {
      final since = status.motorRunningSince;
      ampMsg = since == null
          ? context.l10n.homeMotorMotorRunningNormally
          : context.l10n.homeMotorRunningFor(
              _fmtRun(DateTime.now().difference(since)));
    }
    else if (amps < 0.5)                   { ampMsg = context.l10n.homeMotorMotorOffNoCurrent; }
    else                                   { ampMsg = context.l10n.homeMotorLowCurrent; }

    return _SaasCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Status (left) and live current (right)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(width: 9, height: 9,
                  decoration: BoxDecoration(
                      color: stateColor, shape: BoxShape.circle)),
              const SizedBox(width: 7),
              Flexible(child: Text(stateLabel,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                      color: stateColor))),
            ]),
            const SizedBox(height: 5),
            _ModePill(isAuto: isAuto),
          ])),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(three ? context.l10n.homeMotorCurrent3PhaseHeader : context.l10n.homeMotorMotorCurrentHeader,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    letterSpacing: ls(0.9), color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: [
              TextSpan(text: amps == null ? '\u2014' : amps.toStringAsFixed(1),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900,
                      color: ampColor, height: 1.05)),
              TextSpan(text: ' A', style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary)),
            ])),
          ]),
        ]),
        const SizedBox(height: 8),
        _CurrentBar(amps: amps),
        const SizedBox(height: 5),
        Text.rich(TextSpan(children: [
          TextSpan(text: ampMsg, style: TextStyle(fontSize: 12,
              fontWeight: FontWeight.w700, color: ampColor)),
          TextSpan(text: context.l10n.homeMotorSafeLimitBelow(AppConstants.ctOverloadThresholdAmps.toStringAsFixed(0)),
              style: TextStyle(fontSize: 12,
                  color: AppColors.textSecondary)),
        ])),
        // Fill timer (hub fw 2.7.0+): only while water is at the inlet sensor.
        if (running && !status.isStale && status.inletWetSince != null) ...[
          const SizedBox(height: 8),
          _FillTimer(status: status, maxLevel: config?.maxLevelPercent ?? 100),
        ],
        if (three) ...[
          const SizedBox(height: 4),
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Text('L${i + 1}  ${status.ctAmps[i].toStringAsFixed(1)} A',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: AppColors.forCurrent(status.ctAmps[i]))),
            ],
          ]),
        ],
        const SizedBox(height: 10),

        // Only shown when the buttons are locked: why
        if (locked) ...[
          Row(children: [
            Icon(Icons.lock_outline_rounded, size: 13,
                color: AppColors.textSecondary),
            const SizedBox(width: 5),
            Expanded(child: Text(lockReason ?? '',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, height: 1.3,
                    color: AppColors.textSecondary))),
          ]),
          const SizedBox(height: 8),
        ],

        // Panel with two push buttons, like a starter: OFF (red), ON (green)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
            _pushButton(
              label: context.l10n.homeMotorOffButton, color: const Color(0xFFD32F2F),
              enabled: canStop, locked: locked, glow: running,
              onTap: () => _confirm(context, true)),
            _pushButton(
              label: context.l10n.homeMotorOnButton, color: const Color(0xFF2E9E4F),
              enabled: canStart, locked: locked, glow: false,
              onTap: () => _confirm(context, false)),
          ]),
        ),
      ]),
    );
  }

  /// Round domed push button with the label above it. Vivid when usable,
  /// muted with a lock when not. [glow] = slow pulsing glow (OFF while the
  /// motor is on).
  Widget _pushButton({
    required String label,
    required Color color,
    required bool enabled,
    required bool locked,
    required bool glow,
    required VoidCallback onTap,
  }) {
    final lit = enabled || glow;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
          letterSpacing: ls(1.3),
          color: lit ? AppColors.textPrimary : AppColors.textDisabled)),
      const SizedBox(height: 6),
      AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = glow ? Curves.easeInOut.transform(_pulse.value) : 0.0;
          return _PushDome(
            color: color,
            lit: lit,
            showLock: locked && !glow,
            glow: glow ? 1.0 - t : 0.0,
            onTap: enabled ? onTap : null,
          );
        },
      ),
    ]);
  }

  Future<void> _confirm(BuildContext context, bool stop) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(stop ? context.l10n.homeMotorStopMotor : context.l10n.homeMotorStartMotor,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(stop
            ? context.l10n.homeMotorMotorWillSwitchedOff
            : context.l10n.homeMotorMakeSureSourceHas),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.no)),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor:
                      stop ? AppColors.critical : AppColors.success),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.yes)),
        ],
      ),
    );
    if (ok == true) {
      await widget.onCommand(widget.deviceId,
          stop ? AppConstants.cmdMotorOff : AppConstants.cmdMotorOn);
    }
  }
}

/// Two small tiles with the last 24 hours: how long the motor ran, and the
/// highest current. Numbers come from the history readings; tap opens History.
class _TodayTiles extends ConsumerStatefulWidget {
  const _TodayTiles({required this.deviceId, required this.onTap});
  final String deviceId;
  final VoidCallback onTap;
  @override
  ConsumerState<_TodayTiles> createState() => _TodayTilesState();
}

class _TodayTilesState extends ConsumerState<_TodayTiles> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // History is read once per load, so refresh it every few minutes.
    _timer = Timer.periodic(const Duration(minutes: 3), (_) {
      if (!mounted) return;
      ref.invalidate(deviceHistoryProvider(
          (deviceId: widget.deviceId, range: HistoryRange.h24)));
    });
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  static String _fmt(Duration d) {
    return fmtDuration(d, seconds: false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(deviceHistoryProvider(
        (deviceId: widget.deviceId, range: HistoryRange.h24)));
    final List<HistoryEntryModel>? rows = async.valueOrNull;

    final now   = DateTime.now();
    final start = now.subtract(const Duration(hours: 24));
    const gap   = Duration(minutes: 15);   // longer than this = no data

    var total = Duration.zero;
    var runs  = 0;
    double? peak;
    final spans = <List<double>>[];        // [from, to] as 0..1 of 24 h
    if (rows != null) {
      var prevRunning = false;
      DateTime? prevTime;
      for (var i = 0; i < rows.length; i++) {
        final e = rows[i];
        final a = e.motorCurrentAmps;
        if (a != null && (peak == null || a > peak)) peak = a;
        final running = e.motorState == AppConstants.motorRunning;
        if (running) {
          final nextT = i + 1 < rows.length ? rows[i + 1].timestamp : now;
          var len = nextT.difference(e.timestamp);
          if (len > gap) len = gap;
          if (len.isNegative) len = Duration.zero;
          total += len;
          final from = e.timestamp.difference(start).inSeconds / 86400.0;
          final to   = e.timestamp.add(len).difference(start).inSeconds / 86400.0;
          spans.add([from.clamp(0.0, 1.0), to.clamp(0.0, 1.0)]);
          final newRun = !prevRunning ||
              (prevTime != null && e.timestamp.difference(prevTime) > gap);
          if (newRun) runs++;
        }
        prevRunning = running;
        prevTime = e.timestamp;
      }
    }
    final loading = rows == null && async.isLoading;
    final noData  = rows == null || rows.isEmpty;

    Widget tile({required String label, required Widget body}) =>
      Expanded(child: GestureDetector(
        onTap: widget.onTap,
        child: _SaasCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontSize: 10,
                fontWeight: FontWeight.w700, letterSpacing: ls(0.9),
                color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            body,
          ]),
        ),
      ));

    Widget big(String v, {String? unit, Color? color}) => Text.rich(TextSpan(
        children: [
          TextSpan(text: v, style: TextStyle(fontSize: 22,
              fontWeight: FontWeight.w900, height: 1.1,
              color: color ?? AppColors.textPrimary)),
          if (unit != null)
            TextSpan(text: ' $unit', style: TextStyle(fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary)),
        ]));

    final small = TextStyle(fontSize: 11, color: AppColors.textSecondary);

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      tile(
        label: context.l10n.homeMotorMotorLast24HHeader,
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          big(loading || noData ? '\u2014' : _fmt(total)),
          const SizedBox(height: 2),
          Text(loading ? context.l10n.homeMotorLoading
              : noData ? context.l10n.noReadingsYet
              : context.l10n.homeMotorRunsCount(runs), style: small),
          const SizedBox(height: 8),
          SizedBox(height: 8, child: CustomPaint(
              painter: _RunStripPainter(spans: spans,
                  on: AppColors.success,
                  track: AppColors.border.withValues(alpha: 0.6)),
              size: const Size(double.infinity, 8))),
        ]),
      ),
      const SizedBox(width: 10),
      tile(
        label: context.l10n.homeMotorPeakCurrentHeader,
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          big(peak == null ? '\u2014' : peak.toStringAsFixed(1), unit: 'A',
              color: peak == null ? null : AppColors.forCurrent(peak)),
          const SizedBox(height: 2),
          Text(context.l10n.homeMotorLimit(AppConstants.ctOverloadThresholdAmps.toStringAsFixed(0)),
              style: small),
          const SizedBox(height: 8),
          _CurrentBar(amps: peak),
        ]),
      ),
    ]);
  }
}

/// 24 h strip: grey track with green blocks where the motor was on.
class _RunStripPainter extends CustomPainter {
  _RunStripPainter({required this.spans, required this.on, required this.track});
  final List<List<double>> spans;
  final Color on;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(4));
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    final paint = Paint()..color = on;
    for (final s in spans) {
      final x1 = size.width * s[0];
      final x2 = math.max(size.width * s[1], x1 + 2);   // keep short runs visible
      canvas.drawRect(Rect.fromLTRB(x1, 0, x2, size.height), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RunStripPainter o) =>
      o.spans != spans || o.on != on || o.track != track;
}

/// Thin current bar: green / amber / red zones on a 0..15 A scale, the live
/// value filled in, and a tick at the overload limit.
class _CurrentBar extends StatelessWidget {
  const _CurrentBar({required this.amps});
  final double? amps;

  @override
  Widget build(BuildContext context) {
    const maxA = AppConstants.ctDisplayMaxAmps;
    const lim  = AppConstants.ctOverloadThresholdAmps;
    final a     = amps;
    final frac  = a == null ? 0.0 : (a / maxA).clamp(0.0, 1.0);
    final color = a == null ? AppColors.textDisabled : AppColors.forCurrent(a);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return SizedBox(
        height: 10,
        child: Stack(clipBehavior: Clip.none, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(children: [
              Expanded(flex: 8, child: Container(
                  color: AppColors.forCurrent(4).withValues(alpha: 0.20))),
              Expanded(flex: 2, child: Container(
                  color: AppColors.forCurrent(9).withValues(alpha: 0.28))),
              Expanded(flex: 5, child: Container(
                  color: AppColors.forCurrent(12).withValues(alpha: 0.22))),
            ]),
          ),
          Positioned(left: 0, top: 0, bottom: 0, width: w * frac,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(color: color))),
          Positioned(left: w * lim / maxA - 1, top: -2, bottom: -2, width: 2,
            child: Container(color: AppColors.textPrimary
                .withValues(alpha: 0.45))),
        ]),
      );
    });
  }
}

/// Round domed push button (like a panel start / stop button): dark rim,
/// glossy dome, soft shadow, small press animation.
class _PushDome extends StatefulWidget {
  const _PushDome({
    required this.color, required this.lit, required this.showLock,
    required this.glow, required this.onTap,
  });
  final Color color;
  final bool  lit;
  final bool  showLock;
  final double glow;            // 0..1 glow strength (pulsing OFF)
  final VoidCallback? onTap;
  @override
  State<_PushDome> createState() => _PushDomeState();
}

class _PushDomeState extends State<_PushDome> {
  bool _down = false;

  static Color _shade(Color c, double dl) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + dl).clamp(0.0, 1.0)).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.lit
        ? widget.color
        : Color.lerp(widget.color, AppColors.textDisabled, 0.70)!;
    final rim  = widget.lit ? const Color(0xFF3A3A3A) : AppColors.border;
    const d = 58.0;

    return GestureDetector(
      onTapDown:   widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp:     widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: d, height: d,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: rim,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 7, offset: const Offset(0, 3)),
              if (widget.glow > 0)
                BoxShadow(color: widget.color
                    .withValues(alpha: 0.25 + 0.35 * widget.glow),
                    blurRadius: 10 + 10 * widget.glow, spreadRadius: 1),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.30, -0.40),
                radius: 1.0,
                colors: [_shade(base, 0.16), base, _shade(base, -0.16)],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
            child: Stack(alignment: Alignment.center, children: [
              // soft highlight, top left
              Align(
                alignment: const Alignment(-0.35, -0.55),
                child: Container(
                  width: 22, height: 11,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: widget.lit ? 0.30 : 0.18),
                        Colors.white.withValues(alpha: 0.0)]),
                  ),
                ),
              ),
              if (widget.showLock)
                Icon(Icons.lock_outline_rounded, size: 17,
                    color: Colors.white.withValues(alpha: 0.75)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({required this.isAuto});
  final bool isAuto;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: (isAuto ? AppColors.success : AppColors.warning)
          .withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
          color: (isAuto ? AppColors.success : AppColors.warning)
              .withValues(alpha: 0.4))),
    child: Text(isAuto ? context.l10n.homeMotorAuto : context.l10n.homeMotorManual,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
            color: isAuto ? AppColors.success : AppColors.warning)),
  );
}

class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.isOnline});
  final bool isOnline;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
        color: AppColors.tintAmber,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5))),
    child: Row(children: [
      const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 15),
      const SizedBox(width: 8),
      Expanded(child: Text(
        isOnline ? context.l10n.homeMotorDataMayOutdated
            : context.l10n.homeMotorDeviceOfflineShowingLast,
        style: const TextStyle(fontSize: 12, color: Color(0xFFE65100)))),
    ]),
  );
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _kBg,
    body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
  );
}

class _ErrorScaffold extends StatelessWidget {
  const _ErrorScaffold({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _kBg,
    body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        children: [
      const Icon(Icons.error_outline_rounded, size: 52, color: AppColors.critical),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(message, textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.critical))),
    ])),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
// DEVICE SETTINGS EDITOR
// ═══════════════════════════════════════════════════════════════════════════════
class _DeviceSettingsEditor extends ConsumerStatefulWidget {
  const _DeviceSettingsEditor({
    super.key,
    required this.deviceId,
    required this.config,
    required this.onSignOut,
    this.active = true,
  });
  final String            deviceId;
  final DeviceConfigModel config;
  final VoidCallback      onSignOut;
  /// True while the Settings tab is on screen. Leaving it folds every
  /// section again so it opens fresh next time.
  final bool              active;

  @override
  ConsumerState<_DeviceSettingsEditor> createState() =>
      _DeviceSettingsEditorState();
}

class _DeviceSettingsEditorState
    extends ConsumerState<_DeviceSettingsEditor> {
  // Operating mode + motor
  late String _mode;
  late bool   _motorEnabled;
  late int    _cooldown;
  late int    _motorPhases;   // 1 or 3
  late int    _maxRun;        // max motor run, minutes (10..360)
  late bool   _noRiseAuto;    // level-not-rising: automatic
  late int    _noRiseMin;     // level-not-rising minutes (5..240) when not auto
  late int    _startGrace;    // start grace, seconds (0..20) - electrician
  late int    _inletWait;     // inlet no-water wait, seconds (0 = off)

  // Source
  late String _sourceType;
  late final TextEditingController _customNameCtrl;

  // Tank capacity
  late final TextEditingController _capacityCtrl;

  // Underground tank
  late bool _ugTankEnabled;
  late final TextEditingController _ugCapacityCtrl;
  late final TextEditingController _ugBotCtrl;   // UG bottom float %
  late final TextEditingController _ugMidCtrl;   // UG middle float %

  // Alert rules
  late int    _alertLowLevel;
  late double _alertOverloadAmps;
  late int    _alertOfflineMin;
  late final TextEditingController _alertLowCtrl;
  late final TextEditingController _alertAmpsCtrl;
  late final TextEditingController _alertOfflineCtrl;

  // Level configuration
  late List<int> _levelPercentages; // e.g. [25,50,75,100] or [20,50,100]

  // Motor thresholds — stored as level indices
  late int _motorOnIdx;    // which level index triggers motor ON
  late int _motorOffIdx;   // which level index triggers motor OFF

  // Derived
  int get _levelCount       => _levelPercentages.length;
  int get _minLevel         => _levelPercentages[_motorOnIdx.clamp(0, _levelCount - 1)];
  int get _maxLevel         => _levelPercentages[_motorOffIdx.clamp(0, _levelCount - 1)];
  int get _capacityLitres   {
    return int.tryParse(_capacityCtrl.text.trim()) ?? 1000;
  }
  int get _ugCapacityLitres =>
      int.tryParse(_ugCapacityCtrl.text.trim()) ?? 2000;
  int get _ugBot => int.tryParse(_ugBotCtrl.text.trim()) ?? 0;
  int get _ugMid => int.tryParse(_ugMidCtrl.text.trim()) ?? 0;
  /// UG floats: bottom < middle < top (top is always 100%).
  bool get _ugLevelsValid => _ugBot > 0 && _ugBot < _ugMid && _ugMid < 100;

  static const _saveGroups = ['source', 'oht', 'ug', 'mode', 'motor', 'alerts'];

  @override
  void initState() {
    super.initState();
    _customNameCtrl   = TextEditingController();
    _capacityCtrl     = TextEditingController();
    _ugCapacityCtrl   = TextEditingController();
    _ugBotCtrl        = TextEditingController();
    _ugMidCtrl        = TextEditingController();
    _alertLowCtrl     = TextEditingController();
    _alertAmpsCtrl    = TextEditingController();
    _alertOfflineCtrl = TextEditingController();
    for (final g in _saveGroups) { _loadGroup(g, widget.config); }
    _captureBase();
    for (final c in [_customNameCtrl, _capacityCtrl, _ugCapacityCtrl,
        _ugBotCtrl, _ugMidCtrl, _alertLowCtrl, _alertAmpsCtrl,
        _alertOfflineCtrl]) {
      c.addListener(_refresh);          // keeps the "Save" buttons up to date
    }
  }

  void _refresh() { if (mounted) setState(() {}); }

  /// Copies one settings block from the saved config into the editor fields.
  void _loadGroup(String id, DeviceConfigModel c) {
    switch (id) {
      case 'source':
        _sourceType = c.sourceType;
        _customNameCtrl.text = c.sourceName;
      case 'oht':
        _capacityCtrl.text = c.tankCapacityLitres.toString();
        _levelPercentages = List<int>.from(c.levelPercentages);
        _motorOnIdx  = _closestIdx(_levelPercentages, c.minLevelPercent);
        _motorOffIdx = _closestIdx(_levelPercentages, c.maxLevelPercent);
        if (_motorOffIdx <= _motorOnIdx) {
          _motorOffIdx = (_motorOnIdx + 1).clamp(0, _levelCount - 1);
        }
      case 'ug':
        _ugTankEnabled = c.ugTankEnabled;
        _ugCapacityCtrl.text = c.ugTankCapacityLitres.toString();
        _ugBotCtrl.text = c.ugLevelPercentages[0].toString();
        _ugMidCtrl.text = c.ugLevelPercentages[1].toString();
      case 'mode':
        _mode = c.operatingMode;
      case 'motor':
        _motorEnabled = c.motorEnabled;
        _cooldown = c.cooldownMinutes
            .clamp(DeviceConfigModel.cooldownMinMinutes, 30);
        _maxRun = c.maxRunMinutes.clamp(
            DeviceConfigModel.maxRunMinMinutes, DeviceConfigModel.maxRunMaxMinutes);
        _noRiseAuto = c.noRiseMinutes == 0;
        _noRiseMin = c.noRiseMinutes == 0
            ? 60
            : c.noRiseMinutes.clamp(DeviceConfigModel.noRiseMinMinutes,
                DeviceConfigModel.noRiseMaxMinutes);
        _startGrace = c.startGraceSeconds
            .clamp(0, DeviceConfigModel.startGraceMaxSeconds);
        _inletWait = c.inletWaitSeconds == 0
            ? 0
            : c.inletWaitSeconds.clamp(DeviceConfigModel.inletWaitMinSeconds,
                DeviceConfigModel.inletWaitMaxSeconds);
        _motorPhases = c.motorPhases;
      case 'alerts':
        _alertLowLevel     = c.alertLowLevelPct;
        _alertOverloadAmps = c.alertMotorOverloadAmps;
        _alertOfflineMin   = c.alertOfflineMinutes;
        _alertLowCtrl.text     = c.alertLowLevelPct.toString();
        _alertAmpsCtrl.text    = c.alertMotorOverloadAmps.toStringAsFixed(1);
        _alertOfflineCtrl.text = c.alertOfflineMinutes.toString();
    }
  }

  int _closestIdx(List<int> levels, int pct) {
    int best = 0;
    int bestDiff = (levels[0] - pct).abs();
    for (int i = 1; i < levels.length; i++) {
      final diff = (levels[i] - pct).abs();
      if (diff < bestDiff) { best = i; bestDiff = diff; }
    }
    return best;
  }

  // ── "Has this block changed?" — drives the per-section Save buttons ────────
  final Map<String, String> _base = {};
  String? _savingId;     // block being saved right now
  String? _savedId;      // block that just saved (shows a green tick)

  String _sig(String id) => switch (id) {
    'source' => '$_sourceType|${_customNameCtrl.text.trim()}',
    'oht'    => '${_capacityCtrl.text.trim()}|${_levelPercentages.join(",")}|'
                '$_motorOnIdx|$_motorOffIdx',
    'ug'     => '$_ugTankEnabled|${_ugCapacityCtrl.text.trim()}|'
                '${_ugBotCtrl.text.trim()}|${_ugMidCtrl.text.trim()}',
    'mode'   => _mode,
    'motor'  => '$_motorEnabled|$_cooldown|$_maxRun|$_noRiseAuto|'
                '${_noRiseAuto ? 0 : _noRiseMin}|$_startGrace|$_inletWait|'
                '$_motorPhases',
    'alerts' => '${_alertLowCtrl.text.trim()}|${_alertAmpsCtrl.text.trim()}|'
                '${_alertOfflineCtrl.text.trim()}',
    _        => '',
  };

  void _captureBase([Iterable<String>? ids]) {
    for (final g in ids ?? _saveGroups) { _base[g] = _sig(g); }
  }

  bool _dirty(String id) => _base[id] != null && _base[id] != _sig(id);

  @override
  void didUpdateWidget(_DeviceSettingsEditor old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active &&
        (_openGroups.isNotEmpty || _page != null)) {
      setState(() { _openGroups.clear(); _page = null; });
    }
    if (old.config != widget.config) {
      // Refresh only the blocks the user is not editing, so saving one
      // section never wipes unsaved changes in another.
      final clean = _saveGroups.where((g) => !_dirty(g)).toList();
      for (final g in clean) { _loadGroup(g, widget.config); }
      setState(() => _captureBase(clean));
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _customNameCtrl.dispose();
    _capacityCtrl.dispose();
    _ugCapacityCtrl.dispose();
    _ugBotCtrl.dispose();
    _ugMidCtrl.dispose();
    _alertLowCtrl.dispose();
    _alertAmpsCtrl.dispose();
    _alertOfflineCtrl.dispose();
    super.dispose();
  }

  void _onLevelCountChange(int newCount) {
    setState(() {
      _levelPercentages = newCount == 3
          ? [20, 50, 100]
          : [25, 50, 75, 100];
      _motorOnIdx  = 0;
      _motorOffIdx = _levelCount - 1;
    });
  }

  // ── Search, discard, reset, leave-prompt ───────────────────────────────────
  final TextEditingController _searchCtrl = TextEditingController();
  String _q = '';
  final Map<String, DateTime> _lastSaved = {};

  // Words a person may type for each block (the block title is added too).
  static Map<String, String> get _kw => {
    'appearance': l10nNow.settingsAppearanceThemeLightDark,
    'language':   'language english marathi hindi मराठी हिंदी भाषा translate',
    'source':     l10nNow.settingsWaterSourceTypeBorewell,
    'oht':        l10nNow.settingsOverheadTankOhtTop,
    'ug':         l10nNow.settingsUndergroundTankUgSump,
    'mode':       l10nNow.settingsOperatingModeAutoAutomatic,
    'motor':      l10nNow.settingsMotorSettingsProtectionControl,
    'node':       l10nNow.settingsTankNodeScanPair,
    'firmware':   l10nNow.settingsHubFirmwareUpdateUpgrade,
    'alerts':     l10nNow.settingsAlertAlertsRulesNotification,
  };
  static Map<String, String> get _titles => {
    'appearance': l10nNow.settingsAppearance,     'source': l10nNow.settingsWaterSource,
    'oht':        l10nNow.settingsOverheadTank,  'ug':     l10nNow.settingsUndergroundTank,
    'mode':       l10nNow.settingsOperatingMode, 'motor':  l10nNow.settingsMotorSettings,
    'node':       l10nNow.settingsTankNode,      'firmware': l10nNow.settingsHubFirmware,
    'alerts':     l10nNow.settingsAlertRules,    'language': l10nNow.language,
  };

  /// Every word typed must appear in the block's title or keywords, so
  /// "tank node offline" works. A trailing "s" is ignored ("alerts" finds
  /// "alert").
  bool _matches(String id, String title) {
    if (_q.isEmpty) return true;
    final hay = '$title ${_kw[id] ?? ''}'.toLowerCase();
    for (final raw in _q.split(RegExp(r'\s+'))) {
      if (raw.isEmpty) continue;
      final w = (raw.length > 3 && raw.endsWith('s'))
          ? raw.substring(0, raw.length - 1) : raw;
      if (!hay.contains(w)) return false;
    }
    return true;
  }

  /// True when at least one block that is actually on screen matches.
  bool get _anyMatch {
    final ids = <String>[
      'appearance', 'source', 'oht',
      if (widget.config.sourceType == AppConstants.sourceUgTank) 'ug',
      'mode',
      if (_mode != AppConstants.modeStatusOnly) 'motor',
      'node', 'firmware', 'alerts', 'language',
    ];
    return ids.any((k) => _matches(k, _titles[k]!));
  }

  String _fmtTime(DateTime t) => fmtClock(t);

  bool get hasUnsaved => _saveGroups.any(_dirty);

  /// Puts one block back to what is saved.
  void _discardGroup(String id) {
    _loadGroup(id, widget.config);
    setState(() => _captureBase([id]));
  }

  /// Fills a block with the recommended values. The user still presses Save.
  void _resetGroup(String id) {
    if (id == 'motor') {
      _motorEnabled = true;
      _cooldown     = 10;
      _maxRun       = DeviceConfigModel.defaultMaxRunMinutes;
      _noRiseAuto   = true;
      _noRiseMin    = 60;
      _startGrace   = DeviceConfigModel.defaultStartGraceSeconds;
      _inletWait    = 0;
    } else if (id == 'alerts') {
      _alertLowCtrl.text     = '15';
      _alertAmpsCtrl.text    = '10.0';
      _alertOfflineCtrl.text = '15';
    }
    setState(() {});
  }

  /// Asked when the user taps another tab. True = fine to leave.
  Future<bool> confirmLeave() async {
    if (!hasUnsaved) return true;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.settingsUnsavedChanges),
        content: Text(context.l10n.settingsSomeSettingsWereChanged),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'stay'),
              child: Text(context.l10n.settingsStay)),
          TextButton(onPressed: () => Navigator.pop(ctx, 'discard'),
              child: Text(context.l10n.discard)),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'),
              child: Text(context.l10n.settingsSaveAll)),
        ],
      ),
    );
    if (!mounted) return false;
    if (choice == 'discard') {
      for (final g in _saveGroups.where(_dirty).toList()) {
        _discardGroup(g);
      }
      return true;
    }
    if (choice == 'save') {
      for (final g in _saveGroups.where(_dirty).toList()) {
        await _saveGroup(g);
        if (!mounted) return false;
      }
      return !hasUnsaved;
    }
    return false;
  }

  void _warn(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m), backgroundColor: AppColors.warning,
      behavior: SnackBarBehavior.floating));

  /// Saves ONE settings block. Every other block keeps the value that is
  /// already saved, so unsaved edits elsewhere are never written by accident.
  Future<void> _saveGroup(String id) async {
    final c = widget.config;
    final src = id == 'source', oht = id == 'oht', ug = id == 'ug';
    final mode = id == 'mode', motor = id == 'motor', al = id == 'alerts';

    if (oht && _capacityLitres <= 0) {
      _warn(context.l10n.settingsOverheadTankCapacityMust); return;
    }
    if (src) {
      if (_sourceType == 'custom' && _customNameCtrl.text.trim().isEmpty) {
        _warn(context.l10n.settingsEnterCustomSourceName); return;
      }
    }
    if (ug && _ugTankEnabled && !_ugLevelsValid) {
      _warn(context.l10n.settingsUgLevelsBottomMiddle); return;
    }
    if (al) {
      final amps = double.tryParse(_alertAmpsCtrl.text.trim());
      if (amps == null ||
          amps < DeviceConfigModel.overloadMinAmps ||
          amps > DeviceConfigModel.overloadMaxAmps) {
        _warn(context.l10n.settingsMotorOverloadMustBetween('${DeviceConfigModel.overloadMinAmps}', DeviceConfigModel.overloadMaxAmps.toStringAsFixed(0)));
        return;
      }
    }
    if (oht && _minLevel >= _maxLevel) {
      _warn(context.l10n.settingsMotorLevelMustBelow); return;
    }

    setState(() { _savingId = id; _savedId = null; });
    try {
      await saveDeviceConfig(
        widget.deviceId,
        operatingMode:        mode  ? _mode          : c.operatingMode,
        minLevelPercent:      oht   ? _minLevel      : c.minLevelPercent,
        maxLevelPercent:      oht   ? _maxLevel      : c.maxLevelPercent,
        motorEnabled:         motor ? _motorEnabled  : c.motorEnabled,
        cooldownMinutes:      motor ? _cooldown      : c.cooldownMinutes,
        tankCapacityLitres:   oht   ? _capacityLitres : c.tankCapacityLitres,
        levelPercentages:     oht   ? _levelPercentages : c.levelPercentages,
        sourceType:           src   ? _sourceType    : c.sourceType,
        sourceName:           src   ? _customNameCtrl.text.trim() : c.sourceName,
        ugTankEnabled:          ug ? _ugTankEnabled      : c.ugTankEnabled,
        ugTankCapacityLitres:   ug ? _ugCapacityLitres   : c.ugTankCapacityLitres,
        ugLevelPercentages:     ug
            ? (_ugTankEnabled ? [_ugBot, _ugMid, 100] : null)
            : c.ugLevelPercentages,
        alertLowLevelPct:       al
            ? (int.tryParse(_alertLowCtrl.text) ?? _alertLowLevel)
            : c.alertLowLevelPct,
        alertMotorOverloadAmps: al
            ? (double.tryParse(_alertAmpsCtrl.text) ?? _alertOverloadAmps)
            : c.alertMotorOverloadAmps,
        alertOfflineMinutes:    al
            ? (int.tryParse(_alertOfflineCtrl.text) ?? _alertOfflineMin)
            : c.alertOfflineMinutes,
        inletWaitSeconds:       motor ? _inletWait : c.inletWaitSeconds,
        maxRunMinutes:          motor ? _maxRun    : c.maxRunMinutes,
        noRiseMinutes:          motor
            ? (_noRiseAuto ? 0 : _noRiseMin) : c.noRiseMinutes,
        startGraceSeconds:      motor ? _startGrace : c.startGraceSeconds,
      );
      if (motor) {
        // Motor type (1 or 3 CTs) — saved with the other motor settings.
        await FirebaseFirestore.instance
            .collection(AppConstants.colDevices).doc(widget.deviceId)
            .collection(AppConstants.colConfig).doc(AppConstants.docSettings)
            .set({'motorPhases': _motorPhases}, SetOptions(merge: true));
      }
      if (!mounted) return;
      setState(() {
        _savingId = null; _savedId = id; _captureBase([id]);
        _lastSaved[id] = DateTime.now();
      });
      await Future.delayed(const Duration(seconds: 2));
      if (mounted && _savedId == id) setState(() => _savedId = null);
    } catch (e) {
      if (mounted) {
        setState(() => _savingId = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.settingsSaveFailed(e is ArgumentError ? e.message : e)),
          backgroundColor: AppColors.critical, behavior: SnackBarBehavior.floating));
      }
    }
  }

  /// Save / Discard / Reset row at the bottom of each open settings block.
  Widget _saveBar(String id) {
    final dirty  = _dirty(id);
    final saving = _savingId == id;
    final saved  = _savedId == id && !dirty;
    final last   = _lastSaved[id];
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          saving ? context.l10n.settingsSaving
              : saved ? context.l10n.settingsAllChangesSaved
              : dirty ? context.l10n.settingsYouHaveUnsavedChanges : context.l10n.settingsNoChanges,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: dirty ? AppColors.warning
                  : saved ? AppColors.success : AppColors.textDisabled)),
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(context.l10n.settingsLastSavedTodayAt(_fmtTime(last)),
                style: TextStyle(fontSize: 11,
                    color: AppColors.textSecondary))),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8, runSpacing: 8,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (id == 'motor' || id == 'alerts')
              TextButton.icon(
                onPressed: saving ? null : () => _resetGroup(id),
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: Text(context.l10n.settingsRecommended)),
            if (dirty && !saving)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: () => _discardGroup(id),
                child: Text(context.l10n.discard)),
            SizedBox(height: 42, child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: saved ? AppColors.success : AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
              onPressed: (dirty && !saving) ? () => _saveGroup(id) : null,
              icon: saving
                  ? const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.2))
                  : Icon(saved ? Icons.check_rounded : Icons.save_outlined,
                      size: 18),
              label: Text(saving ? context.l10n.settingsSavingButton : saved ? context.l10n.settingsSaved : context.l10n.settingsSave,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
            )),
          ],
        ),
      ]),
    );
  }

  // ── Settings home: quick switches + a short list; each row opens a page ───
  String? _page;            // null = the list; else the open page id
  bool _quickBusy = false;

  static Map<String, ({String title, IconData icon, Color color,
      List<String> groups})> get _pageDefs => {
    'tanks':  (title: l10nNow.settingsTanksWaterSource, icon: Icons.water_drop_outlined,
        color: Color(0xFF3B8FD9), groups: ['source', 'oht', 'ug']),
    'motor':  (title: l10nNow.settingsMotorControl, icon: Icons.electric_bolt_outlined,
        color: Color(0xFF2E9E6B), groups: ['mode', 'motor']),
    'alerts': (title: l10nNow.settingsAlertsNotifications,
        icon: Icons.notifications_active_outlined,
        color: Color(0xFFD98A00), groups: ['alerts']),
    'node':   (title: l10nNow.settingsTankNodeLink, icon: Icons.sensors_rounded,
        color: Color(0xFF7C5CD2), groups: ['node']),
    'device': (title: l10nNow.settingsHubApp, icon: Icons.system_update_alt_rounded,
        color: Color(0xFF6B7888), groups: ['firmware', 'appearance', 'language']),
  };

  bool _pageDirty(String page) => _pageDefs[page]!.groups
      .any((g) => _saveGroups.contains(g) && _dirty(g));

  String _pageSummary(String page) {
    final c = widget.config;
    switch (page) {
      case 'tanks':
        final ug = c.sourceType == AppConstants.sourceUgTank
            ? context.l10n.settingsSummaryGround(_fmtVol(c.ugTankCapacityLitres)) : '';
        return context.l10n.settingsSummaryTanks(_srcDef(c.sourceType).label, _fmtVol(c.tankCapacityLitres), ug);
      case 'motor':
        if (c.operatingMode == AppConstants.modeAuto) {
          return context.l10n.settingsAutoStartsAtStops('${c.minLevelPercent}', '${c.maxLevelPercent}');
        }
        return c.operatingMode == AppConstants.modeManual
            ? context.l10n.settingsManualYouUseOff
            : context.l10n.settingsStatusOnlyNoMotor;
      case 'alerts':
        return context.l10n.settingsLowLevelOverloadOffline('${c.alertLowLevelPct}', c.alertMotorOverloadAmps.toStringAsFixed(1), '${c.alertOfflineMinutes}');
      case 'node':
        final paired = ref.watch(deviceStatusProvider(widget.deviceId))
            .valueOrNull?.nodePaired == true;
        return paired ? context.l10n.settingsPairedRunLinkCheck
            : context.l10n.settingsNotPairedYetScan;
      default:
        return _firmwareSubtitle();
    }
  }

  /// One settings block by id (conditional blocks return nothing when off).
  /// [flat] = shown open on its own page, without the fold arrow.
  Widget _groupById(String id, {bool flat = false}) {
    switch (id) {
      case 'appearance':
        return _group('appearance', Icons.contrast_rounded, context.l10n.settingsAppearance,
            context.l10n.settingsLightDarkFollowPhone, [const AppearanceCard()],
            flat: flat);
      case 'language':
        return _group('language', Icons.translate_rounded,
            AppLocalizations.of(context).language,
            LocaleController.names[ref.watch(localeProvider).code]!,
            [const LanguageCard()], flat: flat);
      case 'source':
        return _group('source', Icons.water_drop_outlined, context.l10n.settingsWaterSource,
            _srcDef(_sourceType).label, [_sourceSection()],
            saveId: 'source', flat: flat);
      case 'oht':
        return _group('oht', Icons.water_outlined, context.l10n.settingsOverheadTank,
            context.l10n.settingsOhtSummary(_fmtVol(_capacityLitres)), [
          _tankCapacitySection(),
          _levelConfigSection(),
          if (_mode == AppConstants.modeAuto) _thresholdSection(),
        ], saveId: 'oht', flat: flat);
      case 'ug':
        if (widget.config.sourceType != AppConstants.sourceUgTank) {
          return const SizedBox.shrink();
        }
        return _group('ug', Icons.storage_rounded, context.l10n.settingsUndergroundTank,
            _ugTankEnabled ? context.l10n.settingsMonitoring3Floats : context.l10n.settingsMonitoringOff,
            [_ugTankSection()], saveId: 'ug', flat: flat);
      case 'mode':
        return _group('mode', Icons.tune_rounded, context.l10n.settingsOperatingMode,
            _mode == AppConstants.modeAuto
                ? context.l10n.modeAuto
                : _mode == AppConstants.modeManual ? context.l10n.modeManual : context.l10n.modeStatusOnly,
            [_operatingModeSection()], saveId: 'mode', flat: flat);
      case 'motor':
        if (_mode == AppConstants.modeStatusOnly) {
          return const SizedBox.shrink();
        }
        return _group('motor', Icons.electric_bolt_outlined, context.l10n.settingsMotorSettings,
            context.l10n.settingsControlProtectionMotorType,
            [_motorSection(), _motorTypeSection()],
            saveId: 'motor', flat: flat);
      case 'node':
        return _group('node', Icons.sensors_rounded, context.l10n.settingsTankNode,
            context.l10n.settingsScanPairCheckTank, [
          _NodeCard(deviceId: widget.deviceId),
          if (ref.watch(deviceStatusProvider(widget.deviceId))
                  .valueOrNull?.nodePaired == true)
            LinkCheckCard(deviceId: widget.deviceId),
        ], flat: flat);
      case 'firmware':
        return _group('firmware', Icons.system_update_alt_rounded,
            context.l10n.settingsHubFirmware, _firmwareSubtitle(),
            [FirmwareCard(deviceId: widget.deviceId)],
            forceOpen: OtaState.isBusy(ref
                    .watch(deviceStatusProvider(widget.deviceId))
                    .valueOrNull?.otaState ?? ''),
            flat: flat);
      case 'alerts':
        return _group('alerts', Icons.notifications_active_outlined,
            context.l10n.settingsAlertRules, context.l10n.settingsWhatYouGetNotified,
            [_alertRulesSection(), const NotificationsCard()],
            saveId: 'alerts', flat: flat);
    }
    return const SizedBox.shrink();
  }

  static const _allGroupIds = ['appearance', 'language', 'source', 'oht', 'ug', 'mode',
      'motor', 'node', 'firmware', 'alerts'];

  // ── Quick switches (save at once) ──────────────────────────────────────────
  Future<bool> _askYesNo(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.no)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.yes)),
        ],
      ),
    );
    return ok == true;
  }

  /// Saves ONE switch straight away; everything else stays as saved.
  Future<void> _quickSave({String? mode, bool? motorEnabled}) async {
    if ((mode != null && _dirty('mode')) ||
        (motorEnabled != null && _dirty('motor'))) {
      _warn(context.l10n.settingsSaveDiscardChangesMotor);
      return;
    }
    final c = widget.config;
    setState(() => _quickBusy = true);
    try {
      await saveDeviceConfig(widget.deviceId,
        operatingMode:   mode ?? c.operatingMode,
        minLevelPercent: c.minLevelPercent,
        maxLevelPercent: c.maxLevelPercent,
        motorEnabled:    motorEnabled ?? c.motorEnabled,
        cooldownMinutes: c.cooldownMinutes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.l10n.settingsCouldNotSave(e is ArgumentError ? e.message : e)),
            backgroundColor: AppColors.critical,
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _quickBusy = false);
    }
  }

  Widget _quickSettings() {
    final c = widget.config;
    final statusOnly = c.operatingMode == AppConstants.modeStatusOnly;
    final auto = c.operatingMode == AppConstants.modeAuto;
    TextStyle t() => TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
        color: AppColors.textPrimary);
    TextStyle sub() => TextStyle(fontSize: 12, color: AppColors.textSecondary);

    return _SaasCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _secHeader(Icons.bolt_rounded, context.l10n.settingsQuickSettingsHeader),
        const SizedBox(height: 4),
        if (statusOnly)
          ListTile(
            contentPadding: EdgeInsets.zero, dense: true,
            title: Text(context.l10n.modeStatusOnly, style: t()),
            subtitle: Text(context.l10n.settingsMotorControlOffChange, style: sub()),
          )
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.settingsAutoMode, style: t()),
            subtitle: Text(auto
                ? context.l10n.settingsSystemRunsMotorBy
                : context.l10n.settingsYouRunMotorWith,
                style: sub()),
            value: auto,
            activeThumbColor: AppColors.success,
            onChanged: _quickBusy ? null : (v) async {
              final ok = await _askYesNo(
                  v ? context.l10n.settingsSwitchAutoMode : context.l10n.settingsSwitchManualMode,
                  v ? context.l10n.settingsSystemWillStartStop
                    : context.l10n.settingsAutomaticControlStopsYou);
              if (!mounted) return;
              if (ok) {
                await _quickSave(mode: v
                    ? AppConstants.modeAuto : AppConstants.modeManual);
              }
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.settingsQuickMotorControl, style: t()),
            subtitle: Text(context.l10n.settingsTurnOffLockAll, style: sub()),
            value: c.motorEnabled,
            activeThumbColor: AppColors.success,
            onChanged: _quickBusy ? null : (v) async {
              if (!v) {
                final ok = await _askYesNo(context.l10n.settingsLockMotorControl,
                    context.l10n.settingsMotorCannotStartedStopped);
                if (!ok || !mounted) return;
              }
              await _quickSave(motorEnabled: v);
            },
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.settingsBeepWhenTankNode, style: t()),
          subtitle: Text(context.l10n.settingsMotorFaultBeepsAlways, style: sub()),
          value: c.buzzerNodeOffline,
          activeThumbColor: AppColors.success,
          onChanged: (v) async {
            try {
              await setNodeOfflineBeep(widget.deviceId, v);
            } catch (e) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(context.l10n.couldNotSave('$e')),
                  behavior: SnackBarBehavior.floating));
            }
          },
        ),
      ]),
    );
  }

  Widget _pageRow(String page) {
    final d = _pageDefs[page]!;
    final pending = _pageDirty(page);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _SaasCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _page = page),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                    color: d.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11)),
                child: Icon(d.icon, size: 19, color: d.color)),
              const SizedBox(width: 12),
              Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, style: TextStyle(fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(_pageSummary(page), maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.3,
                        color: AppColors.textSecondary)),
              ])),
              if (pending) ...[
                Container(width: 8, height: 8,
                    decoration: const BoxDecoration(
                        color: AppColors.warning, shape: BoxShape.circle)),
                const SizedBox(width: 8),
              ],
              Icon(Icons.chevron_right_rounded,
                  color: AppColors.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _pageView(String page) {
    final d = _pageDefs[page]!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _page = null);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            IconButton(
              tooltip: context.l10n.settingsBack,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() => _page = null)),
            const SizedBox(width: 4),
            Expanded(child: Text(d.title, style: TextStyle(fontSize: 20,
                fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                letterSpacing: ls(-0.4)))),
          ]),
          const SizedBox(height: 12),
          for (final g in d.groups) _groupById(g, flat: true),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_page != null && _q.isEmpty) return _pageView(_page!);
    final searching = _q.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(context.l10n.navSettings, style: TextStyle(fontSize: 20,
            fontWeight: FontWeight.w800, color: AppColors.textPrimary,
            letterSpacing: ls(-0.4))),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          decoration: InputDecoration(
            hintText: context.l10n.settingsSearchSettings,
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _q.isEmpty ? null : IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () => setState(() {
                _searchCtrl.clear(); _q = '';
              })),
            filled: true,
            fillColor: AppColors.cardSubtle,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 16),

        if (searching) ...[
          if (!_anyMatch)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(context.l10n.settingsNoSettingsMatchSearch,
                  style: TextStyle(color: AppColors.textSecondary)))),
          // Search shows the matching blocks, open, ready to edit.
          for (final g in _allGroupIds) _groupById(g),
        ] else ...[
          _quickSettings(),
          const SizedBox(height: 14),
          for (final p in _pageDefs.keys) _pageRow(p),
        ],

        const SizedBox(height: 8),
        // ── Sign out ──────────────────────────────────────────────
        _SaasCard(child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout_outlined, color: AppColors.critical),
          title: Text(context.l10n.signOutCapital,
              style: TextStyle(fontWeight: FontWeight.w600,
                  color: AppColors.critical)),
          onTap: widget.onSignOut,
        )),
        const SizedBox(height: 20),
      ],
    );
  }

  String _firmwareSubtitle() {
    final st  = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final rel = ref.watch(latestFirmwareProvider).valueOrNull;
    if (st == null || st.firmwareVersion.isEmpty) return context.l10n.settingsVersionUpdates;
    if (OtaState.isBusy(st.otaState)) return context.l10n.settingsUpdating('${st.otaProgress}');
    if (rel != null && rel.isNewerThan(st.firmwareVersion)) {
      return context.l10n.settingsFirmwareUpdateAvailable(st.firmwareVersion, rel.version);
    }
    return rel == null
        ? context.l10n.settingsFirmwareNoUpdatesYet(st.firmwareVersion)
        : context.l10n.settingsFirmwareUpToDate(st.firmwareVersion);
  }

  // ── Collapsible settings group ─────────────────────────────────────────────
  final Set<String> _openGroups = {};   // 'firmware' also opens itself while updating

  Widget _group(String id, IconData icon, String title, String subtitle,
      List<Widget> children, {bool forceOpen = false, String? saveId,
      bool flat = false}) {
    if (!_matches(id, title)) return const SizedBox.shrink();
    final open = flat || forceOpen || _q.isNotEmpty || _openGroups.contains(id);
    final pending = saveId != null && _dirty(saveId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _SaasCard(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: flat ? null : () => setState(() {
              open ? _openGroups.remove(id) : _openGroups.add(id);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, size: 19, color: AppColors.primary)),
                const SizedBox(width: 12),
                Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 15,
                      fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12,
                          color: AppColors.textSecondary)),
                ])),
                if (pending) ...[
                  Container(width: 8, height: 8,
                      decoration: const BoxDecoration(
                          color: AppColors.warning, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                ],
                if (!flat)
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textSecondary)),
              ]),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState:
                open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(children: [
                for (int i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  children[i],
                ],
                if (saveId != null) ...[
                  const SizedBox(height: 12),
                  _saveBar(saveId),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  // ── Source configuration ───────────────────────────────────────────────────
  Widget _sourceSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.water_drop_outlined, context.l10n.settingsWaterSourceHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    DropdownButtonFormField<String>(
      // ignore: deprecated_member_use
      value: _sourceType,
      decoration: InputDecoration(
        labelText: context.l10n.settingsWaterSourceType,
        prefixIcon: Icon(_srcDef(_sourceType).icon,
            color: _srcDef(_sourceType).color, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        filled: true,
        fillColor: AppColors.cardSubtle,
      ),
      borderRadius: BorderRadius.circular(12),
      items: _kSrcDefs.map((src) => DropdownMenuItem(
        value: src.id,
        child: Row(children: [
          Icon(src.icon, size: 16, color: src.color),
          const SizedBox(width: 10),
          Text(src.label, style: TextStyle(
              fontSize: 14, color: AppColors.textPrimary)),
        ]),
      )).toList(),
      onChanged: (v) {
        if (v != null) setState(() => _sourceType = v);
      },
    ),
    if (_sourceType == AppConstants.sourceUgTank) ...[
      const SizedBox(height: 10),
      _note(widget.config.sourceType == AppConstants.sourceUgTank
          ? context.l10n.settingsUndergroundTankSSize
          : context.l10n.settingsSaveThenUndergroundTank),
    ] else if (widget.config.sourceType == AppConstants.sourceUgTank) ...[
      const SizedBox(height: 10),
      _note(context.l10n.settingsUndergroundTankMonitoringOnly),
    ],
    if (_sourceType == 'custom') ...[
      const SizedBox(height: 14),
      TextField(
        controller: _customNameCtrl,
        maxLength: 30,
        decoration: InputDecoration(
          labelText: context.l10n.settingsCustomSourceName,
          hintText: context.l10n.settingsEGRiverPump,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          counterText: '',
        ),
      ),
    ],
  ]));

  // ── Tank capacity ──────────────────────────────────────────────────────────
  Widget _tankCapacitySection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.water_damage_outlined, context.l10n.settingsOverheadTankSizeHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    Row(children: [
      Expanded(child: TextField(
        controller: _capacityCtrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: context.l10n.settingsOverheadTankCapacity,
          suffixText: 'L',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 12),
        ),
        onChanged: (_) => setState(() {}),
      )),
    ]),
    const SizedBox(height: 10),
    // Live preview
    if (_capacityLitres > 0)
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(8)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(context.l10n.settingsOhtFullHint,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('${_fmtVol(_capacityLitres)} L',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w700, color: AppColors.success)),
          ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(context.l10n.settingsMotorOnThreshold,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('${_fmtVol((_capacityLitres * _minLevel / 100).round())} L (${"$_minLevel"}%)',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w600, color: AppColors.critical)),
          ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(context.l10n.settingsMotorOffThreshold,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('${_fmtVol((_capacityLitres * _maxLevel / 100).round())} L (${"$_maxLevel"}%)',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w600, color: AppColors.success)),
          ]),
        ]),
      ),
  ]));

  // ── Underground tank ──────────────────────────────────────────────────────
  Widget _ugTankSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.storage_outlined, context.l10n.settingsUndergroundTankHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),

    // Enable / disable toggle
    Row(children: [
      Icon(Icons.storage_outlined, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 8),
      Expanded(child: Text(context.l10n.settingsEnableUgTankMonitoring,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary))),
      Switch.adaptive(
        value: _ugTankEnabled,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.primary,
        onChanged: (v) => setState(() => _ugTankEnabled = v),
      ),
    ]),

    if (_ugTankEnabled) ...[
      const SizedBox(height: 12),
      _ugLiveSummary(),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
          SizedBox(width: 6),
          Expanded(child: Text(
            context.l10n.settingsUgFloatsNote,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          )),
        ]),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _ugCapacityCtrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: context.l10n.settingsUndergroundTankCapacity,
          suffixText: 'L',
          hintText: '2000',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 12),
        ),
      ),
      const SizedBox(height: 14),
      Text(context.l10n.settingsUgLevelSteps,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
              color: AppColors.textSecondary)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _ugPctField(_ugBotCtrl, context.l10n.settingsBottomFloat)),
        const SizedBox(width: 10),
        Expanded(child: _ugPctField(_ugMidCtrl, context.l10n.settingsMiddleFloat)),
        const SizedBox(width: 10),
        Expanded(child: InputDecorator(
          decoration: InputDecoration(
            labelText: context.l10n.settingsTopFloat,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 12),
          ),
          child: Text('100 %',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
        )),
      ]),
    ],
  ]));

  /// Live UG level and volume, read-only, at the top of the UG block.
  Widget _ugLiveSummary() {
    final st = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final ok = st != null && st.ugTankLevelValidity == AppConstants.levelValid;
    final cap = widget.config.ugTankCapacityLitres;
    final lvl = ok ? st.ugTankLevelPercent : 0;
    final vol = ok && cap > 0 ? (cap * lvl / 100).round() : null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.cardSubtle,
          borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.settingsUgLevelHeader, style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w700, letterSpacing: ls(0.6),
              color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(ok ? '$lvl %' : context.l10n.settingsNoReading, style: TextStyle(fontSize: 20,
              fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        ])),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.settingsUgVolumeHeader, style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w700, letterSpacing: ls(0.6),
              color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(vol != null
                  ? '${_fmtVol(vol)} L' : context.l10n.unknown,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          if (cap > 0)
            Text(context.l10n.settingsUgVolumeOf(_fmtVol(cap)), style: TextStyle(fontSize: 11,
                color: AppColors.textSecondary)),
        ])),
      ]),
    );
  }

  Widget _ugPctField(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          suffixText: '%',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 12),
        ),
      );

  // ── Level configuration ────────────────────────────────────────────────────
  Widget _levelConfigSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.show_chart, context.l10n.settingsLevelConfigurationHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    ..._floatHint(),

    // 3-level / 4-level toggle
    Row(children: [
      Expanded(child: _levelCountChip(context.l10n.settings3Level, 3, _levelCount == 3)),
      const SizedBox(width: 10),
      Expanded(child: _levelCountChip(context.l10n.settings4Level, 4, _levelCount == 4)),
    ]),
    const SizedBox(height: 16),

    // Level sliders (all editable except the last which is always 100%)
    for (int i = 0; i < _levelCount; i++) ...[
      _levelSliderRow(i),
      if (i < _levelCount - 1) const SizedBox(height: 8),
    ],

    const SizedBox(height: 14),

    // Mini tank preview
    _MiniTankPreview(levelPercentages: _levelPercentages),
  ]));

  /// Gentle hint when a float the settings need has never been wet.
  /// Only after the motor has run at least once (right after pairing nothing
  /// has been wet yet).
  List<Widget> _floatHint() {
    final st   = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final logs = ref.watch(motorLogsProvider(widget.deviceId)).valueOrNull;
    if (st == null || logs == null || logs.isEmpty) return const [];
    final n = st.floatNotSeen(_levelCount);
    if (n == null) return const [];
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.tintAmber,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 16,
              color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(child: Text(
              context.l10n.settingsFloatNeverWet('$n'),
              style: TextStyle(fontSize: 12, height: 1.4,
                  color: AppColors.textPrimary))),
        ]),
      ),
      const SizedBox(height: 14),
    ];
  }

  Widget _levelCountChip(String label, int count, bool selected) =>
      GestureDetector(
        onTap: () => _onLevelCountChange(count),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withValues(alpha: 0.08)
                : AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 1.5 : 1)),
          child: Center(child: Text(label, style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: selected ? AppColors.primary : AppColors.textSecondary))),
        ),
      );

  Widget _levelSliderRow(int index) {
    final isLast  = index == _levelCount - 1;
    final pct     = _levelPercentages[index];
    final color   = AppColors.forLevel(pct);

    // Compute slider constraints
    final minVal = index == 0 ? 5.0
        : (_levelPercentages[index - 1] + 5).toDouble();
    final maxVal = isLast ? 100.0
        : (_levelPercentages[index + 1] - 5).toDouble().clamp(minVal + 5, 95.0);

    return Row(children: [
      Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Center(child: Text('L${index + 1}',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                color: color))),
      ),
      const SizedBox(width: 10),
      Expanded(child: isLast
          // Last level is always 100% — locked
          ? Row(children: [
              Expanded(child: SliderTheme(
                data: SliderThemeData(
                    disabledActiveTrackColor: AppColors.border,
                    disabledInactiveTrackColor: AppColors.border,
                    disabledThumbColor: AppColors.textDisabled),
                child: Slider(value: 100, min: 50, max: 100,
                    onChanged: null))),
              SizedBox(width: 46,
                  child: Text('100%', textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDisabled))),
            ])
          // Editable
          : Row(children: [
              Expanded(child: Slider(
                value: pct.toDouble().clamp(minVal, maxVal).toDouble(),
                min: minVal, max: maxVal,
                divisions: ((maxVal - minVal) / 5).round().clamp(1, 20),
                activeColor: color,
                onChanged: (v) {
                  setState(() {
                    final newLevels = List<int>.from(_levelPercentages);
                    newLevels[index] = v.round();
                    _levelPercentages = newLevels;
                    // Snap motor thresholds to valid indices
                    if (_motorOnIdx  >= _levelCount) _motorOnIdx  = 0;
                    if (_motorOffIdx >= _levelCount) _motorOffIdx = _levelCount - 1;
                    if (_motorOffIdx <= _motorOnIdx) _motorOffIdx = _motorOnIdx + 1;
                  });
                },
              )),
              SizedBox(width: 46,
                  child: Text('$pct%', textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 12,
                          fontWeight: FontWeight.w700, color: color))),
            ])),
    ]);
  }

  // ── Motor threshold selection ──────────────────────────────────────────────
  Widget _thresholdSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.power_settings_new_outlined, context.l10n.settingsMotorThresholdsHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),

    // Motor ON (level where motor starts — low level)
    Row(children: [
      Container(width: 10, height: 10,
          decoration: const BoxDecoration(
              color: AppColors.critical, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text(context.l10n.settingsMotorStartsWhenLevel,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    ]),
    const SizedBox(height: 8),
    Row(children: List.generate(_levelCount, (i) {
      final pct = _levelPercentages[i];
      final sel = _motorOnIdx == i;
      final valid = i < _motorOffIdx;
      return Expanded(child: Padding(
        padding: EdgeInsets.only(right: i < _levelCount - 1 ? 6 : 0),
        child: GestureDetector(
          onTap: valid ? () => setState(() => _motorOnIdx = i) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: sel ? AppColors.critical.withValues(alpha: 0.1)
                  : valid ? AppColors.cardSubtle
                  : AppColors.divider,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: sel ? AppColors.critical : AppColors.border,
                  width: sel ? 1.5 : 1)),
            child: Column(children: [
              Text('L${i + 1}', style: TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: sel ? AppColors.critical
                      : valid ? AppColors.textPrimary
                      : AppColors.textDisabled)),
              Text('$pct%', style: TextStyle(fontSize: 10,
                  color: sel ? AppColors.critical : AppColors.textSecondary)),
            ]),
          ),
        ),
      ));
    })),

    const SizedBox(height: 16),

    // Motor OFF (level where motor stops — high level)
    Row(children: [
      Container(width: 10, height: 10,
          decoration: const BoxDecoration(
              color: AppColors.success, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text(context.l10n.settingsMotorStopsWhenLevel,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    ]),
    const SizedBox(height: 8),
    Row(children: List.generate(_levelCount, (i) {
      final pct = _levelPercentages[i];
      final sel = _motorOffIdx == i;
      final valid = i > _motorOnIdx;
      return Expanded(child: Padding(
        padding: EdgeInsets.only(right: i < _levelCount - 1 ? 6 : 0),
        child: GestureDetector(
          onTap: valid ? () => setState(() => _motorOffIdx = i) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: sel ? AppColors.success.withValues(alpha: 0.1)
                  : valid ? AppColors.cardSubtle
                  : AppColors.divider,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: sel ? AppColors.success : AppColors.border,
                  width: sel ? 1.5 : 1)),
            child: Column(children: [
              Text('L${i + 1}', style: TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: sel ? AppColors.success
                      : valid ? AppColors.textPrimary
                      : AppColors.textDisabled)),
              Text('$pct%', style: TextStyle(fontSize: 10,
                  color: sel ? AppColors.success : AppColors.textSecondary)),
            ]),
          ),
        ),
      ));
    })),

    const SizedBox(height: 14),

    // Range preview bar
    _LevelRangePreview(minLevel: _minLevel, maxLevel: _maxLevel),
  ]));

  // ── Operating mode ─────────────────────────────────────────────────────────
  Widget _operatingModeSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.tune_outlined, context.l10n.settingsOperatingModeHeader),
    const SizedBox(height: 10),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 12),
    ...[
      (AppConstants.modeAuto,       context.l10n.settingsAuto,
          context.l10n.settingsHubControlsMotorAutomatically),
      (AppConstants.modeManual,     context.l10n.settingsManual,
          context.l10n.settingsControlMotorManuallyFrom),
      (AppConstants.modeStatusOnly, context.l10n.settingsStatusOnly,
          context.l10n.settingsMonitorWaterLevelOnly),
    ].map((m) {
      final (val, label, desc) = m;
      final sel = _mode == val;
      return GestureDetector(
        onTap: () => setState(() => _mode = val),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary.withValues(alpha: 0.07)
                : AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: sel ? AppColors.primary : AppColors.border,
                width: sel ? 1.5 : 1)),
          child: Row(children: [
            Container(width: 18, height: 18,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    color: AppColors.card,
                    border: Border.all(
                        color: sel ? AppColors.primary : AppColors.textDisabled,
                        width: sel ? 5 : 1.5))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(label, style: TextStyle(fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: sel ? AppColors.primary : AppColors.textPrimary)),
              const SizedBox(height: 2),
              Text(desc, style: TextStyle(fontSize: 11,
                  color: AppColors.textSecondary)),
            ])),
          ]),
        ),
      );
    }),
  ]));

  // ── Motor settings ─────────────────────────────────────────────────────────
  Widget _motorSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.electric_bolt_outlined, context.l10n.settingsMotorSettingsHeader),
    const SizedBox(height: 10),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 4),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(context.l10n.settingsMotorControlEnabled,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(context.l10n.settingsDisableLockOutAll,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: _motorEnabled,
      activeThumbColor: AppColors.success,
      onChanged: (v) => setState(() => _motorEnabled = v),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.touch_app_outlined, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(child: Text(
            context.l10n.settingsHubButtonNote,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
      ]),
    ),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.timer_outlined, iconColor: AppColors.info,
      label: context.l10n.settingsCooldownPeriod,
      value: _cooldown.toDouble(),
      min: 2, max: 30, divisions: 14,
      activeColor: AppColors.info, unit: 'min',
      onChanged: (v) => setState(() => _cooldown = v.toInt()),
    ),
    _note(context.l10n.settingsMotorRestsLongAfter),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.timelapse_rounded, iconColor: AppColors.warning,
      label: context.l10n.settingsMaxRunTime,
      value: _maxRun.toDouble(),
      min: DeviceConfigModel.maxRunMinMinutes.toDouble(),
      max: DeviceConfigModel.maxRunMaxMinutes.toDouble(),
      divisions: (DeviceConfigModel.maxRunMaxMinutes -
          DeviceConfigModel.maxRunMinMinutes) ~/ 10,
      activeColor: AppColors.warning, unit: 'min',
      onChanged: (v) => setState(() => _maxRun = (v / 10).round() * 10),
    ),
    _note(context.l10n.settingsMotorStopsWithFault),
    const SizedBox(height: 6),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(context.l10n.settingsLevelNotRisingAutomatic,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(_noRiseAuto
              ? context.l10n.settingsHubLearnsNormalFill
              : context.l10n.settingsFaultIfOneLevel,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: _noRiseAuto,
      activeThumbColor: AppColors.success,
      onChanged: (v) => setState(() => _noRiseAuto = v),
    ),
    if (!_noRiseAuto)
      _sliderRow(
        icon: Icons.trending_flat_rounded, iconColor: AppColors.info,
        label: context.l10n.settingsNoRiseTime,
        value: _noRiseMin.toDouble(),
        min: DeviceConfigModel.noRiseMinMinutes.toDouble(),
        max: DeviceConfigModel.noRiseMaxMinutes.toDouble(),
        divisions: (DeviceConfigModel.noRiseMaxMinutes -
            DeviceConfigModel.noRiseMinMinutes) ~/ 5,
        activeColor: AppColors.info, unit: 'min',
        onChanged: (v) => setState(() => _noRiseMin = (v / 5).round() * 5),
      ),
    const SizedBox(height: 6),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(context.l10n.settingsInletNoWaterCheck,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(context.l10n.settingsStopMotorIfNo,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: _inletWait > 0,
      activeThumbColor: AppColors.success,
      onChanged: (v) => setState(() => _inletWait =
          v ? (_inletWait > 0 ? _inletWait : 120) : 0),
    ),
    if (_inletWait > 0) ...[
      _sliderRow(
        icon: Icons.hourglass_bottom_rounded, iconColor: AppColors.info,
        label: context.l10n.settingsWaitTime,
        value: _inletWait.toDouble(),
        min: DeviceConfigModel.inletWaitMinSeconds.toDouble(),
        max: DeviceConfigModel.inletWaitMaxSeconds.toDouble(),
        divisions: (DeviceConfigModel.inletWaitMaxSeconds -
            DeviceConfigModel.inletWaitMinSeconds) ~/ 10,
        activeColor: AppColors.info, unit: 's',
        onChanged: (v) => setState(() => _inletWait = (v / 10).round() * 10),
      ),
      _note(context.l10n.settingsHowLongWaterMay),
    ],
    const SizedBox(height: 6),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.flash_on_rounded, iconColor: AppColors.critical,
      label: context.l10n.settingsStartGrace,
      value: _startGrace.toDouble(),
      min: 0, max: DeviceConfigModel.startGraceMaxSeconds.toDouble(),
      divisions: DeviceConfigModel.startGraceMaxSeconds,
      activeColor: AppColors.critical, unit: 's',
      onChanged: (v) => setState(() => _startGrace = v.round()),
    ),
    _note(context.l10n.settingsElectricianSettingDuringFirst),
  ]));

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 2),
        child: Text(t, style: TextStyle(
            fontSize: 11, height: 1.35, color: AppColors.textSecondary)),
      );

  // ── Motor type ────────────────────────────────────────────────────────────
  Widget _motorTypeSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.settings_input_component_outlined, context.l10n.settingsMotorTypeHeader),
    const SizedBox(height: 10),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 12),
    Row(children: [
      for (final p in const [1, 3]) ...[
        Expanded(child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _motorPhases = p),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(
              color: _motorPhases == p ? AppColors.primary : AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _motorPhases == p
                  ? AppColors.primary : AppColors.border)),
            child: Column(children: [
              Text(p == 1 ? context.l10n.settingsSinglePhase : context.l10n.settingsThreePhase,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                      color: _motorPhases == p
                          ? Colors.white : AppColors.primary)),
              const SizedBox(height: 2),
              Text(p == 1 ? context.l10n.settings1CtSensor : context.l10n.settings3CtSensors,
                  style: TextStyle(fontSize: 12,
                      color: _motorPhases == p
                          ? Colors.white70 : AppColors.textSecondary)),
            ]),
          ),
        )),
        if (p == 1) const SizedBox(width: 10),
      ],
    ]),
    const SizedBox(height: 10),
    Text(_motorPhases == 1
        ? context.l10n.settingsMotorCurrentReadFrom
        : context.l10n.settingsClampOneCtEach,
        style: TextStyle(fontSize: 12, height: 1.4,
            color: AppColors.textSecondary)),
    const SizedBox(height: 4),
  ]));

  // ── Alert rules ───────────────────────────────────────────────────────────
  Widget _alertRulesSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.notifications_outlined, context.l10n.settingsAlertRulesHeader),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    TextFormField(
      controller: _alertLowCtrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: context.l10n.settingsLowLevelAlert,
        hintText: 'e.g. 15',
        prefixIcon: Icon(Icons.water_drop_outlined),
        helperText: context.l10n.settingsSendAlertWhenLevel,
        border: OutlineInputBorder(),
      ),
      onChanged: (v) => _alertLowLevel = int.tryParse(v) ?? _alertLowLevel,
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: _alertAmpsCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: context.l10n.settingsMotorOverload,
        hintText: 'e.g. 10.0',
        prefixIcon: Icon(Icons.bolt_outlined),
        helperText: context.l10n.settingsAlertWhenMotorCurrent,
        helperMaxLines: 2,               // Hindi needs a second line
        border: OutlineInputBorder(),
      ),
      onChanged: (v) =>
          _alertOverloadAmps = double.tryParse(v) ?? _alertOverloadAmps,
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: _alertOfflineCtrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: context.l10n.settingsOfflineAlertMinutes,
        hintText: 'e.g. 15',
        prefixIcon: Icon(Icons.wifi_off_outlined),
        helperText: context.l10n.settingsSendAlertWhenHub,
        border: OutlineInputBorder(),
      ),
      onChanged: (v) =>
          _alertOfflineMin = int.tryParse(v) ?? _alertOfflineMin,
    ),
    const SizedBox(height: 8),
    // Saves at once (not with the Save button): it is a hub setting of its own.
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(context.l10n.settingsBeepWhenTankNode,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(context.l10n.settingsAlertStillShowsApp,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: widget.config.buzzerNodeOffline,
      onChanged: (v) async {
        try {
          await setNodeOfflineBeep(widget.deviceId, v);
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.l10n.couldNotSave('$e')),
              behavior: SnackBarBehavior.floating));
        }
      },
    ),
    const SizedBox(height: 4),
  ]));

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _secHeader(IconData icon, String label) => Row(children: [
    Icon(icon, size: 14, color: AppColors.textSecondary),
    const SizedBox(width: 6),
    Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
        color: AppColors.textSecondary, letterSpacing: ls(1.0))),
  ]);

  Widget _sliderRow({
    required IconData icon,
    required Color    iconColor,
    required String   label,
    required double   value,
    required double   min,
    required double   max,
    required int      divisions,
    required Color    activeColor,
    required ValueChanged<double> onChanged,
    String unit = '%',
  }) => Row(children: [
    Icon(icon, size: 17, color: iconColor),
    const SizedBox(width: 10),
    Expanded(child: Text(label,
        style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
    Expanded(child: Slider(
        value: value, min: min, max: max, divisions: divisions,
        activeColor: activeColor, onChanged: onChanged)),
    SizedBox(width: 46,
        child: Text('${value.toInt()}$unit', textAlign: TextAlign.right,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                color: activeColor))),
  ]);
}

// ── Mini tank preview (settings) ──────────────────────────────────────────────
class _MiniTankPreview extends StatelessWidget {
  const _MiniTankPreview({required this.levelPercentages});
  final List<int> levelPercentages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.cardSubtle,
          borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Row(children: [
          Icon(Icons.water_outlined, size: 12, color: AppColors.textSecondary),
          SizedBox(width: 5),
          Text(context.l10n.settingsLevelMarkersPreview,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 60,
          child: CustomPaint(
            painter: _HorizontalLevelBar(levelPercentages: levelPercentages),
            size: const Size(double.infinity, 60),
          ),
        ),
      ]),
    );
  }
}

class _HorizontalLevelBar extends CustomPainter {
  _HorizontalLevelBar({required this.levelPercentages});
  final List<int> levelPercentages;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Track
    final trackY = h * 0.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, trackY - 6, w, 12),
          const Radius.circular(6)),
      Paint()..color = AppColors.border,
    );
    // Fill segments
    for (int i = 0; i < levelPercentages.length; i++) {
      final x = w * levelPercentages[i] / 100;
      final color = AppColors.forLevel(levelPercentages[i]);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, trackY - 6, x, 12),
            const Radius.circular(6)),
        Paint()..color = color.withValues(alpha: 0.5),
      );
      // Tick + label
      canvas.drawLine(Offset(x, trackY - 14), Offset(x, trackY + 14),
          Paint()..color = color..strokeWidth = 1.5);
      final tp = TextPainter(
        text: TextSpan(text: 'L${i + 1}\n${levelPercentages[i]}%',
            style: TextStyle(fontSize: 8, color: color,
                fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, 0));
    }
  }

  @override
  bool shouldRepaint(_HorizontalLevelBar old) =>
      old.levelPercentages != levelPercentages;
}

// ── Level range preview ───────────────────────────────────────────────────────
class _LevelRangePreview extends StatelessWidget {
  const _LevelRangePreview({required this.minLevel, required this.maxLevel});
  final int minLevel;
  final int maxLevel;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
        color: AppColors.cardSubtle,
        borderRadius: BorderRadius.circular(10)),
    child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: [
          const Icon(Icons.play_arrow_rounded, size: 13, color: AppColors.critical),
          const SizedBox(width: 4),
          Text(context.l10n.settingsMotorOnAt('$minLevel'),
              style: const TextStyle(fontSize: 11, color: AppColors.critical,
                  fontWeight: FontWeight.w600)),
        ]),
        Row(children: [
          const Icon(Icons.stop_rounded, size: 13, color: AppColors.success),
          const SizedBox(width: 4),
          Text(context.l10n.settingsMotorOffAt('$maxLevel'),
              style: const TextStyle(fontSize: 11, color: AppColors.success,
                  fontWeight: FontWeight.w600)),
        ]),
      ]),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(height: 10, child: Stack(children: [
          Container(color: AppColors.border),
          FractionallySizedBox(widthFactor: maxLevel / 100,
              child: Container(
                  color: AppColors.success.withValues(alpha: 0.3))),
          FractionallySizedBox(widthFactor: minLevel / 100,
              child: Container(
                  color: AppColors.critical.withValues(alpha: 0.4))),
        ])),
      ),
      const SizedBox(height: 4),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('0%', style: TextStyle(fontSize: 9,
            color: AppColors.textDisabled)),
        Text(context.l10n.settingsMotorRunsBetween('$minLevel', '$maxLevel'),
            style: TextStyle(fontSize: 10,
                color: AppColors.textSecondary)),
        Text('100%', style: TextStyle(fontSize: 9,
            color: AppColors.textDisabled)),
      ]),
    ]),
  );
}
