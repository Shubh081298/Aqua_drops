import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/alerts_provider.dart';
import '../../../models/alert_model.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';

Color get _kBg => AppColors.background;
const _kShadow = [
  BoxShadow(color: Color(0x0A172B4D), blurRadius: 12, offset: Offset(0, 4)),
  BoxShadow(color: Color(0x06172B4D), blurRadius:  4, offset: Offset(0, 1)),
];

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key, required this.deviceId});
  final String deviceId;
  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  String _filter = 'all'; // 'all' | 'active' | 'resolved'

  @override
  Widget build(BuildContext context) {
    final alertsAsync = ref.watch(deviceAlertsProvider(widget.deviceId));

    return Container(
      color: _kBg,
      child: alertsAsync.when(
        loading: () => Center(child: CircularProgressIndicator(
            color: AppColors.primary)),
        error: (e, _) => Center(child: Text('$e',
            style: const TextStyle(color: AppColors.critical))),
        data: (alerts) {
          final filtered = _applyFilter(alerts);
          final activeCount = alerts.where((a) => a.isActive).length;

          return Column(children: [
            // Header bar
            Container(
              color: AppColors.card,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Text('Alerts', style: TextStyle(fontSize: 20,
                      fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                      letterSpacing: -0.4)),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: AppColors.critical,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text('$activeCount active',
                          style: const TextStyle(fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
                const SizedBox(height: 10),
                _FilterBar(selected: _filter,
                    onChanged: (f) => setState(() => _filter = f)),
              ]),
            ),
            Divider(height: 1, color: AppColors.border),

            Expanded(
              child: filtered.isEmpty
                  ? _EmptyState(filter: _filter)
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: 10),
                      itemBuilder: (_, i) => _AlertCard(
                        alert: filtered[i],
                        onAcknowledge: filtered[i].isActive
                            ? () => _acknowledge(filtered[i]) : null,
                        onResolve: !filtered[i].isResolved
                            ? () => _resolve(filtered[i]) : null,
                      ),
                    ),
            ),
          ]);
        },
      ),
    );
  }

  List<AlertModel> _applyFilter(List<AlertModel> all) => switch (_filter) {
    'active'   => all.where((a) => a.isActive).toList(),
    'resolved' => all.where((a) => a.isResolved || a.isAcknowledged).toList(),
    _          => all,
  };

  Future<void> _acknowledge(AlertModel a) async {
    try {
      await acknowledgeAlert(a.deviceId, a.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error: $e'), backgroundColor: AppColors.critical,
        behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _resolve(AlertModel a) async {
    try {
      await resolveAlert(a.deviceId, a.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error: $e'), backgroundColor: AppColors.critical,
        behavior: SnackBarBehavior.floating));
    }
  }
}

// ── Filter bar ────────────────────────────────────────────────────────────────
class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(children: [
    for (final (id, label) in [
      ('all',      'All'),
      ('active',   'Active'),
      ('resolved', 'Resolved'),
    ]) ...[
      GestureDetector(
        onTap: () => onChanged(id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected == id
                ? AppColors.primary.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: selected == id
                    ? AppColors.primary : Colors.transparent)),
          child: Text(label, style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600,
              color: selected == id
                  ? AppColors.primary : AppColors.textSecondary)),
        ),
      ),
      if (id != 'resolved') const SizedBox(width: 4),
    ],
  ]);
}

// ── Alert card ────────────────────────────────────────────────────────────────
class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.onAcknowledge,
    required this.onResolve,
  });
  final AlertModel       alert;
  final VoidCallback?    onAcknowledge;
  final VoidCallback?    onResolve;

  @override
  Widget build(BuildContext context) {
    final meta   = _alertMeta(alert.alertType);
    final color  = _statusColor(alert.status);
    final dimmed = alert.isResolved;

    return Opacity(
      opacity: dimmed ? 0.65 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          boxShadow: _kShadow,
          border: alert.isActive
              ? Border.all(color: meta.color.withValues(alpha: 0.35))
              : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Top strip
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: meta.color.withValues(alpha: 0.07),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: meta.color.withValues(alpha: 0.12),
                    shape: BoxShape.circle),
                child: Icon(meta.icon, size: 16, color: meta.color),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(meta.title, style: TextStyle(fontSize: 13,
                    fontWeight: FontWeight.w700, color: meta.color)),
                Text('${alert.timeApprox ? '\u2248 ' : ''}${_fmtTime(alert.createdAt)}',
                    style: TextStyle(fontSize: 11,
                        color: AppColors.textSecondary)),
              ])),
              _StatusPill(status: alert.status, color: color),
            ]),
          ),

          // Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (alert.alertType == AppConstants.alertMotorRelayOff) ...[
                Text('The hub has switched its relay off, but the motor is '
                    'still drawing current. Switch the motor off at the '
                    'starter / main switch now.',
                    style: const TextStyle(fontSize: 13,
                        fontWeight: FontWeight.w700, color: AppColors.critical)),
                const SizedBox(height: 8),
              ] else if (alert.message != null && alert.message!.isNotEmpty) ...[
                Text(alert.message!, style: TextStyle(fontSize: 13,
                    color: AppColors.textPrimary)),
                const SizedBox(height: 8),
              ],
              Row(children: [
                if (alert.level != null) ...[
                  _InfoChip(Icons.water_drop_outlined,
                      'Level: ${alert.level}%',
                      AppColors.forLevel(alert.level!)),
                  const SizedBox(width: 8),
                ],
                if (alert.motorAmps != null) ...[
                  _InfoChip(Icons.bolt_outlined,
                      '${alert.motorAmps!.toStringAsFixed(1)} A',
                      AppColors.forCurrent(alert.motorAmps!)),
                ],
              ]),
              if (alert.acknowledgedAt != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.check_circle_outline, size: 12,
                      color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text('Acknowledged ${_fmtTime(alert.acknowledgedAt!)}',
                      style: TextStyle(fontSize: 11,
                          color: AppColors.textSecondary)),
                ]),
              ],
              if (alert.resolvedAt != null) ...[
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.verified_outlined, size: 12,
                      color: AppColors.success),
                  const SizedBox(width: 4),
                  Text('Resolved ${_fmtTime(alert.resolvedAt!)}',
                      style: const TextStyle(fontSize: 11,
                          color: AppColors.success)),
                ]),
              ],
            ]),
          ),

          // Actions
          if (onAcknowledge != null || onResolve != null) ...[
            Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(children: [
                if (onAcknowledge != null)
                  _ActionBtn(
                    label: 'Acknowledge',
                    icon: Icons.check_outlined,
                    color: AppColors.warning,
                    onTap: onAcknowledge!,
                  ),
                if (onAcknowledge != null && onResolve != null)
                  const SizedBox(width: 10),
                if (onResolve != null)
                  _ActionBtn(
                    label: 'Mark Resolved',
                    icon: Icons.verified_outlined,
                    color: AppColors.success,
                    onTap: onResolve!,
                  ),
              ]),
            ),
            if (onResolve != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text(
                  'Resolving stops the hub beeping. If the problem is still '
                  'there, you\u2019ll get a new alert in 30 minutes.',
                  style: TextStyle(fontSize: 11, height: 1.35,
                      color: AppColors.textSecondary)),
              ),
          ],
        ]),
      ),
    );
  }

  _AlertMetaDef _alertMeta(String type) => switch (type) {
    AppConstants.alertCriticalLow    => _AlertMetaDef(
        Icons.warning_rounded,       'Critical Low Water', AppColors.critical),
    AppConstants.alertMotorAutoStart => _AlertMetaDef(
        Icons.play_circle_outline,   'Motor Auto-Started', AppColors.warning),
    AppConstants.alertTankFull       => _AlertMetaDef(
        Icons.water_damage_outlined, 'Tank Full',          AppColors.success),
    AppConstants.alertDryRun         => _AlertMetaDef(
        Icons.error_outline_rounded, 'Dry Run Detected',  AppColors.critical),
    AppConstants.alertNodeOffline    => _AlertMetaDef(
        Icons.wifi_off_rounded,      'Hub Offline',       AppColors.textDisabled),
    AppConstants.alertMotorOverload  => _AlertMetaDef(
        Icons.bolt_outlined,         'Motor Overload',    AppColors.critical),
    AppConstants.alertMotorRelayOff  => _AlertMetaDef(
        Icons.power_off_outlined,    'Switch off at the starter', AppColors.critical),
    AppConstants.alertMotorFault     => _AlertMetaDef(
        Icons.report_problem_outlined, 'Motor Fault',     AppColors.critical),
    AppConstants.alertUgTankEmpty    => _AlertMetaDef(
        Icons.storage_outlined,      'Underground Tank Empty', AppColors.critical),
    AppConstants.alertSinglePhase    => _AlertMetaDef(
        Icons.flash_off_rounded,     'Phase Lost - Motor Stopped', AppColors.critical),
    AppConstants.alertImbalance      => _AlertMetaDef(
        Icons.balance_rounded,       'Current Imbalance', AppColors.warning),
    AppConstants.alertCurrentDrift   => _AlertMetaDef(
        Icons.trending_up_rounded,   'Running Current Rising', AppColors.warning),
    AppConstants.alertShortCycling   => _AlertMetaDef(
        Icons.repeat_rounded,        'Motor Starting Too Often', AppColors.warning),
    _                                => _AlertMetaDef(
        Icons.notifications_outlined,'Alert',             AppColors.primary),
  };

  Color _statusColor(String s) => switch (s) {
    AppConstants.alertActive       => AppColors.critical,
    AppConstants.alertAcknowledged => AppColors.warning,
    AppConstants.alertResolved     => AppColors.success,
    _                              => AppColors.textDisabled,
  };

  String _fmtTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1)  return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours   < 24) return '${diff.inHours}h ago';
    if (diff.inDays    < 7)  return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _AlertMetaDef {
  const _AlertMetaDef(this.icon, this.title, this.color);
  final IconData icon;
  final String   title;
  final Color    color;
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.color});
  final String status;
  final Color  color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4))),
    child: Text(_label(status), style: TextStyle(fontSize: 10,
        fontWeight: FontWeight.w700, color: color)),
  );
  String _label(String s) => switch (s) {
    AppConstants.alertActive       => '● Active',
    AppConstants.alertAcknowledged => '✓ Acknowledged',
    AppConstants.alertResolved     => '✓ Resolved',
    _                              => s,
  };
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.label, this.color);
  final IconData icon;
  final String   label;
  final Color    color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
          color: color)),
    ]),
  );
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({required this.label, required this.icon,
      required this.color, required this.onTap});
  final String   label;
  final IconData icon;
  final Color    color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.5)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    onPressed: onTap,
    icon: Icon(icon, size: 14),
    label: Text(label, style: const TextStyle(fontSize: 12,
        fontWeight: FontWeight.w700)),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter});
  final String filter;
  @override
  Widget build(BuildContext context) => Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center, children: [
    Container(padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.08),
            shape: BoxShape.circle),
        child: const Icon(Icons.notifications_off_outlined, size: 36,
            color: AppColors.success)),
    const SizedBox(height: 14),
    Text(filter == 'active' ? 'No active alerts' : 'No alerts yet',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
    const SizedBox(height: 6),
    Text('Your system is running normally.',
        style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
  ]));
}
