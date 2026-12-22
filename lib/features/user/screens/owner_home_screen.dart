import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_device_provider.dart';
import '../../../models/device_model.dart';
import '../../../models/device_status_model.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../auth/repositories/auth_repository.dart';
import '../../auth/widgets/confirm_sign_out.dart';
import '../../../widgets/page_header.dart';
import 'search_hub_sheet.dart';
import 'user_dashboard.dart';
import '../widgets/hub_tab_bar.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/model_labels.dart';
import '../../../l10n/locale_controller.dart';

Color get _kBg => AppColors.background;
const _kShadow = [
  BoxShadow(color: Color(0x0A172B4D), blurRadius: 12, offset: Offset(0, 4)),
  BoxShadow(color: Color(0x06172B4D), blurRadius:  4, offset: Offset(0, 1)),
];

/// Entry point for the owner role.
/// • 0 hubs  → empty state with "Add Hub"
/// • 1+ hubs → dashboard with one tab per hub (custom name, live online dot)
///             and a trailing "+ Add Hub" tab. Each hub is fully independent.
class OwnerHomeScreen extends ConsumerWidget {
  const OwnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(userDevicesProvider);

    return devicesAsync.when(
      loading: () => const _LoadingPage(),
      error:   (e, _) => _ErrorPage(message: e.toString()),
      data:    (devices) {
        if (devices.isEmpty) {
          return _DeviceSelectionPage(devices: devices, ref: ref);
        }
        return _OwnerHubsView(devices: devices);
      },
    );
  }
}

/// Holds which hub tab is selected; rebuilds the dashboard per hub.
class _OwnerHubsView extends StatefulWidget {
  const _OwnerHubsView({required this.devices});
  final List<DeviceModel> devices;
  @override
  State<_OwnerHubsView> createState() => _OwnerHubsViewState();
}

class _OwnerHubsViewState extends State<_OwnerHubsView> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    // Keep the selection if that hub still exists, otherwise fall back to first.
    final current = widget.devices.firstWhere(
      (d) => d.deviceId == _selectedId,
      orElse: () => widget.devices.first,
    );
    return UserDashboard(
      key: ValueKey(current.deviceId),
      deviceId:   current.deviceId,
      deviceName: current.deviceName,
      hubTabs: HubTabBar(
        devices:    widget.devices,
        selectedId: current.deviceId,
        onSelect:   (d) => setState(() => _selectedId = d.deviceId),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DEVICE SELECTION PAGE (shown when owner has 0 or 2+ devices)
// ═══════════════════════════════════════════════════════════════════════════════
class _DeviceSelectionPage extends StatelessWidget {
  const _DeviceSelectionPage({required this.devices, required this.ref});
  final List<DeviceModel> devices;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(context),
      body: devices.isEmpty
          ? _noDeviceBody()
          : _deviceGrid(context),
      floatingActionButton: devices.isEmpty ? null : FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.wifi_find_outlined, color: Colors.white),
        label: Text(context.l10n.addHubButton,
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
        onPressed: () => SearchHubSheet.show(context),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) => AppBar(
    backgroundColor: AppColors.card,
    foregroundColor: AppColors.primary,
    elevation: 0,
    scrolledUnderElevation: 0,
    shape: Border(bottom: BorderSide(color: AppColors.border)),
    automaticallyImplyLeading: false,
    title: Row(children: [
      Container(
        width: 34, height: 34,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.all(3),
        child: Image.asset(AppConstants.logoIcon, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(
                Icons.water_drop_outlined, size: 17, color: AppColors.primary)),
      ),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Aqua Drops', style: TextStyle(fontSize: 14,
              fontWeight: FontWeight.w700, letterSpacing: ls(-0.2), height: 1.1)),
          Text(context.l10n.hubListOwner, style: TextStyle(fontSize: 10,
              color: AppColors.textSecondary, fontWeight: FontWeight.w500, height: 1.1)),
        ],
      ),
    ]),
    actions: [
      IconButton(
        icon: const Icon(Icons.logout_outlined, size: 20),
        tooltip: context.l10n.signOut,
        onPressed: () async {
          if (!await confirmSignOut(context)) return;
          await ref.read(authRepositoryProvider).signOut();
          if (context.mounted) {
            Navigator.pushReplacementNamed(context, '/login');
          }
        },
      ),
    ],
  );

  Widget _noDeviceBody() => Center(child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle),
          child: Icon(Icons.devices_outlined, size: 56,
              color: AppColors.primary)),
      const SizedBox(height: 20),
      Text(l10nNow.hubListNoDevicesYet,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
              color: AppColors.textPrimary)),
      const SizedBox(height: 8),
      Text(
        l10nNow.hubListIfHubAlreadyPowered,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary, height: 1.5),
      ),
      const SizedBox(height: 28),
      Builder(builder: (ctx) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.wifi_find_outlined, size: 20),
        label: Text(l10nNow.hubListSearchHub,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        onPressed: () async {
          final claimed = await SearchHubSheet.show(ctx);
          if (claimed) {
            // Provider auto-refreshes via Firestore stream — nothing extra needed
          }
        },
      )),
    ]),
  ));

  Widget _deviceGrid(BuildContext context) => LayoutBuilder(
    builder: (ctx, constraints) {
      final cols = constraints.maxWidth >= 680 ? 2 : 1;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageHeader(
              title: context.l10n.hubListMyDevices,
              subtitle: context.l10n.hubListTanksHubsAtGlance),
          const SizedBox(height: 16),
          // Summary banner
          _SummaryBanner(devices: devices),
          const SizedBox(height: 16),
          // Device grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              mainAxisExtent: 210,   // fixed height: no empty gap on wide screens
            ),
            itemCount: devices.length,
            itemBuilder: (_, i) => _DeviceCard(
              device: devices[i],
              onTap: () => _openDevice(context, devices[i]),
            ),
          ),
        ],
      );
    },
  );

  void _openDevice(BuildContext context, DeviceModel device) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => UserDashboard(
        deviceId:   device.deviceId,
        deviceName: device.deviceName,
      ),
    ));
  }
}

// ── Summary banner ─────────────────────────────────────────────────────────────
class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({required this.devices});
  final List<DeviceModel> devices;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.primary, Color(0xFF0369A1)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(children: [
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.hubListDevicesAssigned(devices.length),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                color: Colors.white, letterSpacing: ls(-0.4))),
        const SizedBox(height: 2),
        Text(context.l10n.hubListTapDeviceMonitorControl,
            style: TextStyle(fontSize: 12, color: Colors.white70)),
      ])),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            shape: BoxShape.circle),
        child: const Icon(Icons.water_drop_outlined, color: Colors.white,
            size: 24),
      ),
    ]),
  );
}

// ── Device card with live status ───────────────────────────────────────────────
class _DeviceCard extends ConsumerWidget {
  const _DeviceCard({required this.device, required this.onTap});
  final DeviceModel  device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(deviceStatusProvider(device.deviceId));
    final configAsync = ref.watch(deviceConfigProvider(device.deviceId));
    final config      = configAsync.valueOrNull;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _kShadow,
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Device name + online badge
          Row(children: [
            Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(device.deviceName,
                  style: TextStyle(fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary, letterSpacing: ls(-0.3)),
                  overflow: TextOverflow.ellipsis),
              if (device.location != null && device.location!.isNotEmpty)
                Row(children: [
                  Icon(Icons.location_on_outlined, size: 11,
                      color: AppColors.textSecondary),
                  const SizedBox(width: 3),
                  Expanded(child: Text(device.location!,
                      style: TextStyle(fontSize: 11,
                          color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis)),
                ]),
            ])),
            const SizedBox(width: 8),
            statusAsync.when(
              loading: () => SizedBox(width: 60, height: 22,
                  child: LinearProgressIndicator(
                      color: AppColors.primary, minHeight: 2)),
              error: (_, _) => const SizedBox.shrink(),
              data: (s) => _OnlinePill(isOnline: s?.isOnline ?? false),
            ),
          ]),

          const Spacer(),

          // Status + level + mini tank (merged for one provider read)
          statusAsync.when(
            loading: () => const SizedBox.shrink(),
            error:   (_, _) => const SizedBox.shrink(),
            data: (status) {
              if (status == null) return const _WaitingChip();
              final pct   = status.waterLevelPercent;
              final valid = status.levelValidity == AppConstants.levelValid;
              // Stage (Empty/Low/Half/High/Full) comes from which float is wet.
              final stage = valid ? config?.ohtStage(pct) : null;
              final color = !valid
                  ? AppColors.textDisabled
                  : stage != null
                      ? AppColors.forStage(stage) : AppColors.forLevel(pct);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _LiveStatusRow(status: status, config: config),
                    const SizedBox(height: 8),
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Text(valid ? '$pct%' : context.l10n.unknown,
                          style: TextStyle(fontSize: 22,
                              fontWeight: FontWeight.w900, color: color,
                              letterSpacing: ls(-1))),
                      if (stage != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color: color.withValues(alpha: 0.35)),
                          ),
                          child: Text(stage.text(context.l10n),
                              style: TextStyle(fontSize: 10,
                                  fontWeight: FontWeight.w800, color: color)),
                        ),
                      ],
                    ]),
                    if (valid && config != null && config.tankCapacityLitres > 0)
                      Text('${_fmtVol(config.volumeAtPercent(pct))} L',
                          style: TextStyle(fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: color.withValues(alpha: 0.7))),
                  ])),
                  const SizedBox(width: 10),
                  _MiniTank(levelPct: valid ? pct : 0, color: color),
                ],
              );
            },
          ),

          const SizedBox(height: 10),

          // Tap hint
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(context.l10n.hubListOpenDashboard,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
            const SizedBox(width: 3),
            Icon(Icons.arrow_forward_rounded, size: 13,
                color: AppColors.primary),
          ]),
        ]),
      ),
    );
  }

  String _fmtVol(int v) {
    if (v < 1000) return '$v';
    final s = v.toString();
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }
}

// ── Live status row inside card ────────────────────────────────────────────────
class _LiveStatusRow extends StatelessWidget {
  const _LiveStatusRow({required this.status, required this.config});
  final DeviceStatusModel  status;
  final dynamic            config; // DeviceConfigModel? — optional

  @override
  Widget build(BuildContext context) {
    final motorColor = AppColors.forMotorState(
        status.motorState, status.motorConfirmedRunning);
    final motorLabel = _motorLabel(status.motorState,
        status.motorConfirmedRunning);
    final isAuto = status.motorMode == AppConstants.motorModeAuto;

    return Row(children: [
      _MiniChip(icon: Icons.power_settings_new_outlined,
          label: motorLabel, color: motorColor),
      const SizedBox(width: 8),
      _MiniChip(icon: Icons.tune,
          label: isAuto ? context.l10n.modeAuto : context.l10n.modeManual,
          color: isAuto ? AppColors.success : AppColors.warning),
      if (status.activeAlertCount > 0) ...[
        const SizedBox(width: 8),
        _MiniChip(icon: Icons.notifications_active_outlined,
            label: '${status.activeAlertCount}',
            color: AppColors.critical),
      ],
    ]);
  }

  String _motorLabel(String s, bool c) => switch (s) {
    AppConstants.motorIdle      => l10nNow.hubListIdle,
    AppConstants.motorRequested => l10nNow.hubListStarting,
    AppConstants.motorRunning   => c ? l10nNow.hubListRunning : l10nNow.hubListStarting,
    AppConstants.motorStopping  => l10nNow.hubListStopping,
    AppConstants.motorCooldown  => l10nNow.hubListCooldown,
    AppConstants.motorFault     => l10nNow.hubListFault,
    _                           => l10nNow.unknown,
  };
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.label,
      required this.color});
  final IconData icon;
  final String   label;
  final Color    color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
          color: color)),
    ]),
  );
}

class _OnlinePill extends StatelessWidget {
  const _OnlinePill({required this.isOnline});
  final bool isOnline;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
        color: (isOnline ? AppColors.success : AppColors.textDisabled)
            .withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: (isOnline ? AppColors.success : AppColors.textDisabled)
                .withValues(alpha: 0.4))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 6, height: 6,
          decoration: BoxDecoration(
              color: isOnline ? AppColors.success : AppColors.textDisabled,
              shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(isOnline ? context.l10n.online : context.l10n.offline,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
              color: isOnline ? AppColors.success
                  : AppColors.textDisabled)),
    ]),
  );
}

class _WaitingChip extends StatelessWidget {
  const _WaitingChip();
  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(Icons.wifi_off_rounded, size: 13, color: AppColors.textDisabled),
    SizedBox(width: 5),
    Text(context.l10n.hubListWaitingFirstReading,
        style: TextStyle(fontSize: 11, color: AppColors.textDisabled)),
  ]);
}

// ── Loading / Error pages ──────────────────────────────────────────────────────
// ── Mini tank visualisation ──────────────────────────────────────────────────
class _MiniTank extends StatelessWidget {
  const _MiniTank({required this.levelPct, required this.color});
  final int   levelPct;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fill = (levelPct / 100.0).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36, height: 48,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border, width: 1.5),
            borderRadius: BorderRadius.circular(6),
          ),
          clipBehavior: Clip.antiAlias,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOut,
              height: 48.0 * fill,
              color: color.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text('$levelPct%', style: TextStyle(
            fontSize: 9, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _kBg,
    body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
  );
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _kBg,
    body: Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.error_outline_rounded, size: 52,
            color: AppColors.critical),
        const SizedBox(height: 14),
        Text(message, textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.critical)),
      ]),
    )),
  );
}
