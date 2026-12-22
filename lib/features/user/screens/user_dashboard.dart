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
import '../../../models/level_stage.dart';
import '../../../app_colors.dart';
import '../../../theme/appearance_card.dart';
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

const _kSrcDefs = <_SrcDef>[
  _SrcDef('open_well',     'Open Well',      Icons.water,                 Color(0xFF0EA5E9)),
  _SrcDef('ug_tank',       'UG Tank',        Icons.storage,               Color(0xFF64748B)),
  _SrcDef('borewell',      'Borewell',       Icons.settings_backup_restore, Color(0xFF7C3AED)),
  _SrcDef('river',         'River',          Icons.waves,                 Color(0xFF0284C7)),
  _SrcDef('municipal',     'Municipal',      Icons.location_city,         Color(0xFF059669)),
  _SrcDef('overhead_tank', 'Overhead Tank',  Icons.water_damage,          Color(0xFF0369A1)),
  _SrcDef('rainwater',     'Rainwater',      Icons.grain,                 Color(0xFF4338CA)),
  _SrcDef('custom',        'Custom',         Icons.tune,                  Color(0xFF94A3B8)),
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
      return _dashboardScaffold(widget.deviceId!, widget.deviceName ?? 'My Tank');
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
    appBar: _buildAppBar('My Tank', null, false, 'open_well', ''),
    body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        children: [
      Container(padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle),
          child: Icon(Icons.water_drop_outlined, size: 56,
              color: AppColors.primary)),
      const SizedBox(height: 20),
      Text('No device assigned',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
              color: AppColors.textPrimary)),
      const SizedBox(height: 8),
      Text('Contact your administrator.',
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
              Text('Waiting for first reading…',
                  style: TextStyle(fontSize: 16, color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 6),
              Text('Hub will connect once powered on.',
                  style: TextStyle(fontSize: 13, color: AppColors.textDisabled)),
            ])));
        }
        return Scaffold(
          backgroundColor: _kBg,
          appBar: _buildAppBar(deviceName, status.activeAlertCount,
              status.isOnline, src.id, config?.sourceName ?? ''),
          body: IndexedStack(index: _currentTab, children: [
            _homeTab(deviceId, status, config),
            HistoryScreen(deviceId: deviceId),
            AlertsScreen(deviceId: deviceId),
            _settingsTab(deviceId),
          ]),
          bottomNavigationBar: _bottomNav(status.activeAlertCount),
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
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                  letterSpacing: -0.2, height: 1.1)),
          Text(sourceType == 'custom' && sourceName.isNotEmpty
                  ? sourceName : src.label,
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500, height: 1.1)),
        ])),
        const SizedBox(width: 8),
        _OnlineBadge(isOnline: isOnline),
      ]),
      actions: [
        if (alertCount != null && alertCount > 0)
          Stack(children: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined, size: 22),
              onPressed: () => setState(() => _currentTab = 2)),
            Positioned(right: 8, top: 8, child: Container(
              width: 16, height: 16,
              decoration: const BoxDecoration(
                  color: AppColors.critical, shape: BoxShape.circle),
              child: Center(child: Text('$alertCount',
                  style: const TextStyle(color: Colors.white, fontSize: 9,
                      fontWeight: FontWeight.bold))))),
          ]),
        IconButton(
          icon: const Icon(Icons.logout_outlined, size: 20),
          tooltip: 'Sign out',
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

          // Last 24 h at a glance (tap to open History)
          _TodayTiles(deviceId: deviceId,
              onTap: () => setState(() => _currentTab = 1)),
          const SizedBox(height: 14),

          // Motor health (from the CT readings)
          MotorHealthCard(deviceId: deviceId, status: status),
          const SizedBox(height: 14),

          // Motor control — always full width
          _MotorCard(deviceId: deviceId, status: status, onCommand: _sendCmd),

          // Command status feedback banner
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

          // Water filled / used today (estimated from the level history)
          _WaterTodayCard(deviceId: deviceId, config: config,
              onTap: () => setState(() => _currentTab = 1)),
        ]),
      );
    });
  }

  // Desktop: tank left, status + sensors right
  Widget _wideLayout(String deviceId, DeviceStatusModel status, DeviceConfigModel? config) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 260,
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
        label: 'Hub',
        value: status.isOnline ? 'Online' : 'Offline',
        valueColor: status.isOnline ? AppColors.success : AppColors.textDisabled,
        subtitle: status.nodePaired == true
            ? 'Node signal: ${_signalLabel(status.nodeSignal)}' : null,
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
      const NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
      const NavigationDestination(
          icon: Icon(Icons.show_chart_rounded), label: 'History'),
      NavigationDestination(
        icon: Badge(isLabelVisible: alertCount > 0, label: Text('$alertCount'),
            child: const Icon(Icons.notifications_outlined)),
        label: 'Alerts',
      ),
      const NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded), label: 'Settings'),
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
        content: Text('Error: $e'), backgroundColor: AppColors.critical,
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

    return _SaasCard(padding: EdgeInsets.zero, child: Column(children: [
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
          const Text('WATER SYSTEM',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                  color: Colors.white70, letterSpacing: 1.0)),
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
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(children: [
          // ── Overhead tank info, top right ─────────────────────────
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: !isOnline
                ? Padding(
                    padding: const EdgeInsets.only(top: 4, right: 10),
                    child: Text('Last known level · hub offline',
                        style: TextStyle(fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)))
                : const SizedBox.shrink()),
            _TankInfoBlock.oht(status, config, alignEnd: true),
          ]),
          const SizedBox(height: 8),

          // ── Water system: source → pipe → motor → pipe → tank ─────
          // One continuous pipe; the level ruler sits beside the tank.
          AnimatedBuilder(
            animation: Listenable.merge([fillAnim, waveCtrl, flowCtrl]),
            builder: (ctx, _) => Opacity(
              opacity: isOnline ? 1.0 : 0.55,
              child: WaterSystemScene(
                levelPercent:     level,
                isValid:          isValid,
                inletFlowing:     flowing,
                animValue:        fillAnim.value,
                wavePhase:        flowing
                    ? waveCtrl.value * 2 * math.pi : 0.0,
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
                motorInfo: Column(crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min, children: [
                  Text(src.id == 'borewell' ? 'SUBMERSIBLE PUMP' : 'MOTOR / PUMP',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 9, fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary, letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  Text(
                    isRunning ? 'Running' : _motorStaticLabel(status.motorState),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
                        color: motorColor)),
                ]),
                sourceInfo: (src.id == 'ug_tank' && config?.ugActive == true)
                    ? const SizedBox.shrink()
                    : Column(crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min, children: [
                  Text(srcName, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
                          color: src.color)),
                  Text('Water Source', style: TextStyle(fontSize: 10,
                      color: AppColors.textSecondary)),
                  if (src.id == 'ug_tank') ...[
                    const SizedBox(height: 3),
                    Text('Level monitoring off',
                        style: TextStyle(fontSize: 9,
                            color: AppColors.textDisabled)),
                  ],
                ]),
              ),
            ),
          ),
          if (src.id == 'ug_tank' && config?.ugActive == true) ...[
            const SizedBox(height: 8),
            // UG tank info, bottom left
            Align(alignment: Alignment.centerLeft,
                child: _TankInfoBlock.ug(status, config, alignEnd: false)),
          ],
          const SizedBox(height: 10),
          // Hub name, exactly as the owner set it.
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.router_outlined, size: 15,
                color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(child: Text(hubName.isEmpty ? 'My Hub' : hubName,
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
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours   < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  String _motorStaticLabel(String s) => switch (s) {
    'idle'      => 'Idle',
    'requested' => 'Starting…',
    'running'   => 'Starting…',
    'stopping'  => 'Stopping…',
    'cooldown'  => 'Cooldown',
    'fault'     => 'Fault',
    _           => 'Standby',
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
    return (label: 'No node', color: AppColors.textDisabled);
  }
  if (s.isStale) return (label: 'Unknown', color: AppColors.textDisabled);
  if (s.levelValidity == AppConstants.levelValid) {
    return (label: 'Online', color: AppColors.success);
  }
  if (s.levelValidity == 'fault') {
    return (label: 'Float fault', color: AppColors.warning);
  }
  return (label: 'Offline', color: AppColors.critical);
}

({String label, Color color}) _ugNodeState(DeviceStatusModel s) {
  if (s.isStale) return (label: 'Unknown', color: AppColors.textDisabled);
  if (s.ugTankLevelValidity == AppConstants.levelValid) {
    return (label: 'Online', color: AppColors.success);
  }
  if (s.ugTankLevelValidity == 'fault') {
    return (label: 'Float fault', color: AppColors.warning);
  }
  return (label: 'Offline', color: AppColors.critical);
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
  });

  factory _TankInfoBlock.oht(DeviceStatusModel s, DeviceConfigModel? c,
      {required bool alignEnd}) {
    final valid = s.levelValidity == AppConstants.levelValid;
    final stage = valid ? c?.ohtStage(s.waterLevelPercent) : null;
    return _TankInfoBlock(
      title: 'OVERHEAD TANK',
      state: _ohtNodeState(s),
      valid: valid,
      percent: s.waterLevelPercent,
      stageLabel: stage?.label,
      color: !valid ? AppColors.textDisabled
          : stage != null ? AppColors.forStage(stage)
          : AppColors.forLevel(s.waterLevelPercent),
      capacityLitres: c?.tankCapacityLitres ?? 0,
      validity: s.levelValidity,
      alignEnd: alignEnd,
    );
  }

  factory _TankInfoBlock.ug(DeviceStatusModel s, DeviceConfigModel? c,
      {required bool alignEnd}) {
    final valid = s.ugTankLevelValidity == AppConstants.levelValid;
    final stage = valid ? c?.ugStage(s.ugTankLevelPercent) : null;
    return _TankInfoBlock(
      title: 'UG TANK',
      state: _ugNodeState(s),
      valid: valid,
      percent: s.ugTankLevelPercent,
      stageLabel: stage?.label,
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

  @override
  Widget build(BuildContext context) {
    final ok  = validity == AppConstants.levelValid;
    final bad = validity == 'fault';
    final fc  = ok ? AppColors.success
        : bad ? AppColors.critical : AppColors.textDisabled;
    final vol = capacityLitres <= 0
        ? '—'
        : '${valid ? _fmtVol((capacityLitres * percent / 100).round()) : '—'}'
          ' / ${_fmtVol(capacityLitres)} L';
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final main  = alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start;

    Widget line(List<Widget> kids) =>
        Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: main,
            children: kids);

    return Column(crossAxisAlignment: cross, mainAxisSize: MainAxisSize.min,
        children: [
      Text(title, style: TextStyle(fontSize: 10,
          fontWeight: FontWeight.w800, color: AppColors.textSecondary,
          letterSpacing: 0.8)),
      const SizedBox(height: 5),
      _StatusMark(label: state.label, color: state.color),
      const SizedBox(height: 5),
      line([
        Text(valid ? '$percent%' : '—', style: TextStyle(fontSize: 26,
            fontWeight: FontWeight.w900, color: color, height: 1.0,
            letterSpacing: -1)),
        if (stageLabel != null) ...[
          const SizedBox(width: 6),
          Text(stageLabel!, style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w800, color: color)),
        ],
      ]),
      const SizedBox(height: 3),
      Text(vol, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
          color: AppColors.textPrimary)),
      const SizedBox(height: 4),
      line([
        Icon(ok ? Icons.check_circle : bad ? Icons.error : Icons.help_outline,
            size: 14, color: fc),
        const SizedBox(width: 4),
        Text('Floats ${ok ? 'OK' : bad ? 'wrong' : 'no data'}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                color: fc)),
      ]),
    ]);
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
    child: Text(isAuto ? '⚡ Auto' : '✋ Manual',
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
        isOnline ? 'Data may be outdated'
            : 'Device offline — showing last reading',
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
  static const Map<String, String> _kw = {
    'appearance': 'appearance theme light dark mode system display colour color night',
    'source':     'water source type borewell well municipal supply tanker custom name',
    'oht':        'overhead tank oht top tank size volume capacity litres liters float floats level levels percent threshold motor start stop minimum maximum',
    'ug':         'underground tank ug sump size volume capacity litres liters float floats top middle bottom level monitoring',
    'mode':       'operating mode auto automatic manual status only local control',
    'motor':      'motor settings protection control enabled lock cooldown rest max run time level not rising no rise inlet no water check wait grace start motor type phase single three pump',
    'node':       'tank node scan pair paired sensor link check signal radio noise strength rssi snr quality replace offline',
    'firmware':   'hub firmware update upgrade ota version install',
    'alerts':     'alert alerts rules notification notifications phone push test low level overload current amps offline tank node beep buzzer sound siren',
  };
  static const Map<String, String> _titles = {
    'appearance': 'Appearance',     'source': 'Water Source',
    'oht':        'Overhead Tank',  'ug':     'Underground Tank',
    'mode':       'Operating Mode', 'motor':  'Motor Settings',
    'node':       'Tank Node',      'firmware': 'Hub Firmware',
    'alerts':     'Alert Rules',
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
      'node', 'firmware', 'alerts',
    ];
    return ids.any((k) => _matches(k, _titles[k]!));
  }

  String _fmtTime(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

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
        title: const Text('Unsaved changes'),
        content: const Text('Some settings were changed but not saved. '
            'What would you like to do?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'stay'),
              child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('Discard')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Save all')),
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
      _warn('Overhead tank capacity must be greater than 0'); return;
    }
    if (src) {
      if (_sourceType == 'custom' && _customNameCtrl.text.trim().isEmpty) {
        _warn('Enter a custom source name'); return;
      }
    }
    if (ug && _ugTankEnabled && !_ugLevelsValid) {
      _warn('UG levels: bottom < middle < 100 (e.g. 20 / 50 / 100)'); return;
    }
    if (al) {
      final amps = double.tryParse(_alertAmpsCtrl.text.trim());
      if (amps == null ||
          amps < DeviceConfigModel.overloadMinAmps ||
          amps > DeviceConfigModel.overloadMaxAmps) {
        _warn('Motor overload must be between '
            '${DeviceConfigModel.overloadMinAmps} and '
            '${DeviceConfigModel.overloadMaxAmps.toStringAsFixed(0)} A');
        return;
      }
    }
    if (oht && _minLevel >= _maxLevel) {
      _warn('Motor ON level must be below the motor OFF level'); return;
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
          content: Text('Save failed: ${e is ArgumentError ? e.message : e}'),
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
          saving ? 'Saving\u2026'
              : saved ? 'All changes saved'
              : dirty ? 'You have unsaved changes' : 'No changes',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: dirty ? AppColors.warning
                  : saved ? AppColors.success : AppColors.textDisabled)),
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('Last saved today at ${_fmtTime(last)}',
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
                label: const Text('Recommended')),
            if (dirty && !saving)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: () => _discardGroup(id),
                child: const Text('Discard')),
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
              label: Text(saving ? 'Saving' : saved ? 'Saved' : 'Save',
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

  static const _pageDefs = <String, ({String title, IconData icon, Color color,
      List<String> groups})>{
    'tanks':  (title: 'Tanks and water source', icon: Icons.water_drop_outlined,
        color: Color(0xFF3B8FD9), groups: ['source', 'oht', 'ug']),
    'motor':  (title: 'Motor and control', icon: Icons.electric_bolt_outlined,
        color: Color(0xFF2E9E6B), groups: ['mode', 'motor']),
    'alerts': (title: 'Alerts and notifications',
        icon: Icons.notifications_active_outlined,
        color: Color(0xFFD98A00), groups: ['alerts']),
    'node':   (title: 'Tank node and link', icon: Icons.sensors_rounded,
        color: Color(0xFF7C5CD2), groups: ['node']),
    'device': (title: 'Hub and app', icon: Icons.system_update_alt_rounded,
        color: Color(0xFF6B7888), groups: ['firmware', 'appearance']),
  };

  bool _pageDirty(String page) => _pageDefs[page]!.groups
      .any((g) => _saveGroups.contains(g) && _dirty(g));

  String _pageSummary(String page) {
    final c = widget.config;
    switch (page) {
      case 'tanks':
        final ug = c.sourceType == AppConstants.sourceUgTank
            ? ' \u00b7 Ground ${_fmtVol(c.ugTankCapacityLitres)} L' : '';
        return '${_srcDef(c.sourceType).label} \u00b7 '
            'Roof ${_fmtVol(c.tankCapacityLitres)} L$ug';
      case 'motor':
        if (c.operatingMode == AppConstants.modeAuto) {
          return 'Auto \u00b7 starts at ${c.minLevelPercent}%, '
              'stops at ${c.maxLevelPercent}%';
        }
        return c.operatingMode == AppConstants.modeManual
            ? 'Manual \u00b7 you use the ON and OFF buttons'
            : 'Status only \u00b7 no motor control';
      case 'alerts':
        return 'Low level ${c.alertLowLevelPct}% \u00b7 overload '
            '${c.alertMotorOverloadAmps.toStringAsFixed(1)} A \u00b7 '
            'offline ${c.alertOfflineMinutes} min';
      case 'node':
        final paired = ref.watch(deviceStatusProvider(widget.deviceId))
            .valueOrNull?.nodePaired == true;
        return paired ? 'Paired \u00b7 run a link check here'
            : 'Not paired yet \u00b7 scan and pair';
      default:
        return _firmwareSubtitle();
    }
  }

  /// One settings block by id (conditional blocks return nothing when off).
  /// [flat] = shown open on its own page, without the fold arrow.
  Widget _groupById(String id, {bool flat = false}) {
    switch (id) {
      case 'appearance':
        return _group('appearance', Icons.contrast_rounded, 'Appearance',
            'Light, dark or follow phone', [const AppearanceCard()],
            flat: flat);
      case 'source':
        return _group('source', Icons.water_drop_outlined, 'Water Source',
            _srcDef(_sourceType).label, [_sourceSection()],
            saveId: 'source', flat: flat);
      case 'oht':
        return _group('oht', Icons.water_outlined, 'Overhead Tank',
            '${_fmtVol(_capacityLitres)} L \u00b7 float levels and motor logic', [
          _tankCapacitySection(),
          _levelConfigSection(),
          if (_mode == AppConstants.modeAuto) _thresholdSection(),
        ], saveId: 'oht', flat: flat);
      case 'ug':
        if (widget.config.sourceType != AppConstants.sourceUgTank) {
          return const SizedBox.shrink();
        }
        return _group('ug', Icons.storage_rounded, 'Underground Tank',
            _ugTankEnabled ? 'Monitoring on \u00b7 3 floats' : 'Monitoring off',
            [_ugTankSection()], saveId: 'ug', flat: flat);
      case 'mode':
        return _group('mode', Icons.tune_rounded, 'Operating Mode',
            _mode == AppConstants.modeAuto
                ? 'Auto'
                : _mode == AppConstants.modeManual ? 'Manual' : 'Status only',
            [_operatingModeSection()], saveId: 'mode', flat: flat);
      case 'motor':
        if (_mode == AppConstants.modeStatusOnly) {
          return const SizedBox.shrink();
        }
        return _group('motor', Icons.electric_bolt_outlined, 'Motor Settings',
            'Control, protection and motor type',
            [_motorSection(), _motorTypeSection()],
            saveId: 'motor', flat: flat);
      case 'node':
        return _group('node', Icons.sensors_rounded, 'Tank Node',
            'Scan, pair and check the tank node link', [
          _NodeCard(deviceId: widget.deviceId),
          if (ref.watch(deviceStatusProvider(widget.deviceId))
                  .valueOrNull?.nodePaired == true)
            LinkCheckCard(deviceId: widget.deviceId),
        ], flat: flat);
      case 'firmware':
        return _group('firmware', Icons.system_update_alt_rounded,
            'Hub Firmware', _firmwareSubtitle(),
            [FirmwareCard(deviceId: widget.deviceId)],
            forceOpen: OtaState.isBusy(ref
                    .watch(deviceStatusProvider(widget.deviceId))
                    .valueOrNull?.otaState ?? ''),
            flat: flat);
      case 'alerts':
        return _group('alerts', Icons.notifications_active_outlined,
            'Alert Rules', 'What you get notified about',
            [_alertRulesSection(), const NotificationsCard()],
            saveId: 'alerts', flat: flat);
    }
    return const SizedBox.shrink();
  }

  static const _allGroupIds = ['appearance', 'source', 'oht', 'ug', 'mode',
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
              child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes')),
        ],
      ),
    );
    return ok == true;
  }

  /// Saves ONE switch straight away; everything else stays as saved.
  Future<void> _quickSave({String? mode, bool? motorEnabled}) async {
    if ((mode != null && _dirty('mode')) ||
        (motorEnabled != null && _dirty('motor'))) {
      _warn('Save or discard your changes in Motor and control first');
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
            content: Text('Could not save: ${e is ArgumentError ? e.message : e}'),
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
        _secHeader(Icons.bolt_rounded, 'QUICK SETTINGS'),
        const SizedBox(height: 4),
        if (statusOnly)
          ListTile(
            contentPadding: EdgeInsets.zero, dense: true,
            title: Text('Status only', style: t()),
            subtitle: Text('Motor control is off. Change it under '
                'Motor and control.', style: sub()),
          )
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Auto mode', style: t()),
            subtitle: Text(auto
                ? 'The system runs the motor by tank level'
                : 'You run the motor with the ON and OFF buttons',
                style: sub()),
            value: auto,
            activeThumbColor: AppColors.success,
            onChanged: _quickBusy ? null : (v) async {
              final ok = await _askYesNo(
                  v ? 'Switch to Auto mode?' : 'Switch to Manual mode?',
                  v ? 'The system will start and stop the motor by itself, '
                      'based on the tank level.'
                    : 'Automatic control stops. You will use the ON and '
                      'OFF buttons.');
              if (!mounted) return;
              if (ok) {
                await _quickSave(mode: v
                    ? AppConstants.modeAuto : AppConstants.modeManual);
              }
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Motor control', style: t()),
            subtitle: Text('Turn off to lock all motor commands', style: sub()),
            value: c.motorEnabled,
            activeThumbColor: AppColors.success,
            onChanged: _quickBusy ? null : (v) async {
              if (!v) {
                final ok = await _askYesNo('Lock motor control?',
                    'The motor cannot be started or stopped from the app '
                    'until you turn this back on.');
                if (!ok || !mounted) return;
              }
              await _quickSave(motorEnabled: v);
            },
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Beep when tank node is offline', style: t()),
          subtitle: Text('Motor fault beeps always stay on', style: sub()),
          value: c.buzzerNodeOffline,
          activeThumbColor: AppColors.success,
          onChanged: (v) async {
            try {
              await setNodeOfflineBeep(widget.deviceId, v);
            } catch (e) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Could not save: $e'),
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
              tooltip: 'Back',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() => _page = null)),
            const SizedBox(width: 4),
            Expanded(child: Text(d.title, style: TextStyle(fontSize: 20,
                fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                letterSpacing: -0.4))),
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
        Text('Settings', style: TextStyle(fontSize: 20,
            fontWeight: FontWeight.w800, color: AppColors.textPrimary,
            letterSpacing: -0.4)),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          decoration: InputDecoration(
            hintText: 'Search settings',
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
              child: Center(child: Text('No settings match your search',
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
          title: const Text('Sign Out',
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
    if (st == null || st.firmwareVersion.isEmpty) return 'Version and updates';
    if (OtaState.isBusy(st.otaState)) return 'Updating\u2026 ${st.otaProgress}%';
    if (rel != null && rel.isNewerThan(st.firmwareVersion)) {
      return 'v${st.firmwareVersion} \u00b7 Update available v${rel.version}';
    }
    return rel == null
        ? 'v${st.firmwareVersion} \u00b7 No updates yet'
        : 'v${st.firmwareVersion} \u00b7 Up to date';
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
    _secHeader(Icons.water_drop_outlined, 'WATER SOURCE'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    DropdownButtonFormField<String>(
      // ignore: deprecated_member_use
      value: _sourceType,
      decoration: InputDecoration(
        labelText: 'Water Source Type',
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
          ? 'The underground tank\u2019s size and float levels are set in the '
            'Underground Tank menu. The overhead tank size is in the Overhead '
            'Tank menu.'
          : 'Save this, then an Underground Tank menu appears for its size '
            'and float levels.'),
    ] else if (widget.config.sourceType == AppConstants.sourceUgTank) ...[
      const SizedBox(height: 10),
      _note('Underground tank monitoring is only for the UG Tank source. '
          'It switches off when you save another source.'),
    ],
    if (_sourceType == 'custom') ...[
      const SizedBox(height: 14),
      TextField(
        controller: _customNameCtrl,
        maxLength: 30,
        decoration: InputDecoration(
          labelText: 'Custom source name',
          hintText: 'e.g. River pump, Roof tank…',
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
    _secHeader(Icons.water_damage_outlined, 'OVERHEAD TANK SIZE'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    Row(children: [
      Expanded(child: TextField(
        controller: _capacityCtrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'Overhead Tank Capacity',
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
            Text('Overhead tank full (100%)',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('${_fmtVol(_capacityLitres)} L',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w700, color: AppColors.success)),
          ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Motor ON threshold',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('${_fmtVol((_capacityLitres * _minLevel / 100).round())} L (${"$_minLevel"}%)',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w600, color: AppColors.critical)),
          ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Motor OFF threshold',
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
    _secHeader(Icons.storage_outlined, 'UNDERGROUND TANK'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),

    // Enable / disable toggle
    Row(children: [
      Icon(Icons.storage_outlined, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 8),
      Expanded(child: Text('Enable UG tank monitoring',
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
            'UG tank uses 3 float switches wired to the hub (bottom → top). '
            'Empty UG stops the motor.',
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
          labelText: 'Underground Tank Capacity',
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
      Text('UG level steps (3 floats)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
              color: AppColors.textSecondary)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _ugPctField(_ugBotCtrl, 'Bottom float')),
        const SizedBox(width: 10),
        Expanded(child: _ugPctField(_ugMidCtrl, 'Middle float')),
        const SizedBox(width: 10),
        Expanded(child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Top float',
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
          Text('UG LEVEL', style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w700, letterSpacing: 0.6,
              color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(ok ? '$lvl %' : 'No reading', style: TextStyle(fontSize: 20,
              fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        ])),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('UG VOLUME', style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w700, letterSpacing: 0.6,
              color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(vol != null
                  ? '${_fmtVol(vol)} L' : '—',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          if (cap > 0)
            Text('of ${_fmtVol(cap)} L', style: TextStyle(fontSize: 11,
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
    _secHeader(Icons.show_chart, 'LEVEL CONFIGURATION'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    ..._floatHint(),

    // 3-level / 4-level toggle
    Row(children: [
      Expanded(child: _levelCountChip('3-Level', 3, _levelCount == 3)),
      const SizedBox(width: 10),
      Expanded(child: _levelCountChip('4-Level', 4, _levelCount == 4)),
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
              'Float $n has never been wet. If the tank has been full since '
              'pairing, check its wiring.',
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
    _secHeader(Icons.power_settings_new_outlined, 'MOTOR THRESHOLDS'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),

    // Motor ON (level where motor starts — low level)
    Row(children: [
      Container(width: 10, height: 10,
          decoration: const BoxDecoration(
              color: AppColors.critical, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text('Motor starts when level falls to:',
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
      Text('Motor stops when level reaches:',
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
    _secHeader(Icons.tune_outlined, 'OPERATING MODE'),
    const SizedBox(height: 10),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 12),
    ...[
      (AppConstants.modeAuto,       '⚡  Auto',
          'Hub controls motor automatically based on level thresholds'),
      (AppConstants.modeManual,     '✋  Manual',
          'Control the motor manually from the app'),
      (AppConstants.modeStatusOnly, '👁️  Status only',
          'Monitor water level only — no motor control'),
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
    _secHeader(Icons.electric_bolt_outlined, 'MOTOR SETTINGS'),
    const SizedBox(height: 10),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 4),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Motor control enabled',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text('Disable to lock out all motor commands',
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
            'Hub button: hold for 3 seconds to start / stop the motor (manual mode).',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
      ]),
    ),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.timer_outlined, iconColor: AppColors.info,
      label: 'Cooldown period',
      value: _cooldown.toDouble(),
      min: 2, max: 30, divisions: 14,
      activeColor: AppColors.info, unit: 'min',
      onChanged: (v) => setState(() => _cooldown = v.toInt()),
    ),
    _note('The motor rests this long after every run, in Auto and Manual. '
        'After a power cut it also waits at least 3 minutes before starting.'),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.timelapse_rounded, iconColor: AppColors.warning,
      label: 'Max run time',
      value: _maxRun.toDouble(),
      min: DeviceConfigModel.maxRunMinMinutes.toDouble(),
      max: DeviceConfigModel.maxRunMaxMinutes.toDouble(),
      divisions: (DeviceConfigModel.maxRunMaxMinutes -
          DeviceConfigModel.maxRunMinMinutes) ~/ 10,
      activeColor: AppColors.warning, unit: 'min',
      onChanged: (v) => setState(() => _maxRun = (v / 10).round() * 10),
    ),
    _note('The motor stops with a fault if it runs longer than this.'),
    const SizedBox(height: 6),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Level not rising: automatic',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(_noRiseAuto
              ? 'The hub learns the normal fill speed'
              : 'Fault if one level step takes longer than the time below',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: _noRiseAuto,
      activeThumbColor: AppColors.success,
      onChanged: (v) => setState(() => _noRiseAuto = v),
    ),
    if (!_noRiseAuto)
      _sliderRow(
        icon: Icons.trending_flat_rounded, iconColor: AppColors.info,
        label: 'No-rise time',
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
      title: Text('Inlet no-water check',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text('Stop the motor if no water reaches the tank inlet',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: _inletWait > 0,
      activeThumbColor: AppColors.success,
      onChanged: (v) => setState(() => _inletWait =
          v ? (_inletWait > 0 ? _inletWait : 120) : 0),
    ),
    if (_inletWait > 0) ...[
      _sliderRow(
        icon: Icons.hourglass_bottom_rounded, iconColor: AppColors.info,
        label: 'Wait time',
        value: _inletWait.toDouble(),
        min: DeviceConfigModel.inletWaitMinSeconds.toDouble(),
        max: DeviceConfigModel.inletWaitMaxSeconds.toDouble(),
        divisions: (DeviceConfigModel.inletWaitMaxSeconds -
            DeviceConfigModel.inletWaitMinSeconds) ~/ 10,
        activeColor: AppColors.info, unit: 's',
        onChanged: (v) => setState(() => _inletWait = (v / 10).round() * 10),
      ),
      _note('How long water may take to reach the inlet after the motor starts '
          '(longer pipe = longer wait).'),
    ],
    const SizedBox(height: 6),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 10),
    _sliderRow(
      icon: Icons.flash_on_rounded, iconColor: AppColors.critical,
      label: 'Start grace',
      value: _startGrace.toDouble(),
      min: 0, max: DeviceConfigModel.startGraceMaxSeconds.toDouble(),
      divisions: DeviceConfigModel.startGraceMaxSeconds,
      activeColor: AppColors.critical, unit: 's',
      onChanged: (v) => setState(() => _startGrace = v.round()),
    ),
    _note('Electrician setting. During the first seconds of a run the overload '
        'alarm only trips at 3\u00d7 the overload value (motor start current). '
        'Leave at 5 s unless your electrician says otherwise.'),
  ]));

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 2),
        child: Text(t, style: TextStyle(
            fontSize: 11, height: 1.35, color: AppColors.textSecondary)),
      );

  // ── Motor type ────────────────────────────────────────────────────────────
  Widget _motorTypeSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.settings_input_component_outlined, 'MOTOR TYPE'),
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
              Text(p == 1 ? 'Single phase' : 'Three phase',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                      color: _motorPhases == p
                          ? Colors.white : AppColors.primary)),
              const SizedBox(height: 2),
              Text(p == 1 ? '1 CT sensor' : '3 CT sensors',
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
        ? 'Motor current is read from CT 1 only.'
        : 'Clamp one CT on each phase (L1, L2, L3). The app shows all three '
          'currents and the motor stops on phase loss or imbalance.',
        style: TextStyle(fontSize: 12, height: 1.4,
            color: AppColors.textSecondary)),
    const SizedBox(height: 4),
  ]));

  // ── Alert rules ───────────────────────────────────────────────────────────
  Widget _alertRulesSection() => _SaasCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    _secHeader(Icons.notifications_outlined, 'ALERT RULES'),
    const SizedBox(height: 12),
    Divider(height: 1, color: AppColors.border),
    const SizedBox(height: 14),
    TextFormField(
      controller: _alertLowCtrl,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Low Level Alert (%)',
        hintText: 'e.g. 15',
        prefixIcon: Icon(Icons.water_drop_outlined),
        helperText: 'Send alert when level drops below this %',
        border: OutlineInputBorder(),
      ),
      onChanged: (v) => _alertLowLevel = int.tryParse(v) ?? _alertLowLevel,
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: _alertAmpsCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Motor Overload (A)',
        hintText: 'e.g. 10.0',
        prefixIcon: Icon(Icons.bolt_outlined),
        helperText: 'Alert when motor current exceeds this (0.5\u2013200 A)',
        border: OutlineInputBorder(),
      ),
      onChanged: (v) =>
          _alertOverloadAmps = double.tryParse(v) ?? _alertOverloadAmps,
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: _alertOfflineCtrl,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Offline Alert (minutes)',
        hintText: 'e.g. 15',
        prefixIcon: Icon(Icons.wifi_off_outlined),
        helperText: 'Send alert when hub is silent for this many minutes',
        border: OutlineInputBorder(),
      ),
      onChanged: (v) =>
          _alertOfflineMin = int.tryParse(v) ?? _alertOfflineMin,
    ),
    const SizedBox(height: 8),
    // Saves at once (not with the Save button): it is a hub setting of its own.
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Beep when tank node is offline',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text('The alert still shows in the app. Motor fault beeps '
          'always stay on. Changes right away.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      value: widget.config.buzzerNodeOffline,
      onChanged: (v) async {
        try {
          await setNodeOfflineBeep(widget.deviceId, v);
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Could not save: $e'),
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
        color: AppColors.textSecondary, letterSpacing: 1.0)),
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
          Text('Level markers preview',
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
          Text('Motor ON at $minLevel%',
              style: const TextStyle(fontSize: 11, color: AppColors.critical,
                  fontWeight: FontWeight.w600)),
        ]),
        Row(children: [
          const Icon(Icons.stop_rounded, size: 13, color: AppColors.success),
          const SizedBox(width: 4),
          Text('Motor OFF at $maxLevel%',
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
        Text('Motor runs between $minLevel%–$maxLevel%',
            style: TextStyle(fontSize: 10,
                color: AppColors.textSecondary)),
        Text('100%', style: TextStyle(fontSize: 9,
            color: AppColors.textDisabled)),
      ]),
    ]),
  );
}
