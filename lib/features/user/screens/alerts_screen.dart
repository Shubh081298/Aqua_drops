import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/alerts_provider.dart';
import '../../../models/alert_model.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/locale_controller.dart';
import '../../../l10n/hub_text.dart';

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
  bool _showAllEarlier = false;
  static const int _earlierLimit = 5;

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
          // Unresolved alerts get cards with buttons; resolved ones fold
          // into one-line rows under "Earlier".
          final visible = alerts.where((a) => !a.cleared).toList();
          final needs   = visible.where((a) => !a.isResolved).toList();
          final earlier = visible.where((a) => a.isResolved).toList();
          final activeCount = visible.where((a) => a.isActive).length;
          final showNeeds   = _filter != 'resolved';
          final showEarlier = _filter != 'active';
          final nothing = (!showNeeds || needs.isEmpty) &&
                          (!showEarlier || earlier.isEmpty);
          final shownEarlier = _showAllEarlier
              ? earlier : earlier.take(_earlierLimit).toList();

          return Column(children: [
            // Header bar
            Container(
              color: AppColors.card,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Text(context.l10n.navAlerts, style: TextStyle(fontSize: 20,
                      fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                      letterSpacing: ls(-0.4))),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: AppColors.critical,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text(context.l10n.alertsActive('$activeCount'),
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
              child: nothing
                  ? _EmptyState(filter: _filter)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      children: [
                        if (showNeeds && needs.isNotEmpty) ...[
                          _SectionLabel(context.l10n.alertsNeedsAttentionHeader(needs.length)),
                          for (final a in needs) Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _AlertCard(
                              alert: a,
                              onAcknowledge: a.isActive
                                  ? () => _acknowledge(a) : null,
                              onResolve: () => _resolve(a),
                            ),
                          ),
                        ] else if (_filter == 'all' && needs.isEmpty) ...[
                          _SectionLabel(context.l10n.alertsNeedsAttention0Header),
                          const _AllClearCard(),
                        ],
                        if (showEarlier && earlier.isNotEmpty) ...[
                          _SectionLabel(context.l10n.alertsEarlierHeader(earlier.length),
                              actionLabel: context.l10n.alertsClearAll,
                              onAction: () => _clearAll(earlier.length)),
                          _EarlierList(alerts: shownEarlier,
                              onClear: _clearOne),
                          if (earlier.length > _earlierLimit)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: () => setState(
                                    () => _showAllEarlier = !_showAllEarlier),
                                child: Text(_showAllEarlier
                                    ? context.l10n.alertsShowFewer
                                    : context.l10n.alertsShowAll(earlier.length)),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
          ]);
        },
      ),
    );
  }

  void _error(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.l10n.errorWithDetails('$e')), backgroundColor: AppColors.critical,
      behavior: SnackBarBehavior.floating));
  }

  /// "Clear" only hides resolved alerts from this list; the history is kept.
  Future<void> _clearOne(AlertModel a) async {
    try {
      await clearAlert(a.deviceId, a.id);
    } catch (e) {
      _error(e);
    }
  }

  Future<void> _clearAll(int count) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.alertsClearResolvedAlerts),
        content: Text(context.l10n.alertsClearConfirmBody(count)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.clear)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final n = await clearResolvedAlerts(widget.deviceId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.alertsClearedCount(n)),
        behavior: SnackBarBehavior.floating));
    } catch (e) {
      _error(e);
    }
  }

  Future<void> _acknowledge(AlertModel a) async {
    try {
      await acknowledgeAlert(a.deviceId, a.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.errorWithDetails('$e')), backgroundColor: AppColors.critical,
        behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _resolve(AlertModel a) async {
    try {
      await resolveAlert(a.deviceId, a.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.errorWithDetails('$e')), backgroundColor: AppColors.critical,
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
      ('all',      context.l10n.alertsAll),
      ('active',   context.l10n.alertsFilterActive),
      ('resolved', context.l10n.alertsResolved),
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

// ── Section label ─────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.actionLabel, this.onAction});
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
    child: Row(children: [
      Expanded(child: Text(text, style: TextStyle(fontSize: 11,
          fontWeight: FontWeight.w700, letterSpacing: ls(0.9),
          color: AppColors.textSecondary))),
      if (actionLabel != null)
        GestureDetector(
          onTap: onAction,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(actionLabel!, style: TextStyle(fontSize: 12,
                fontWeight: FontWeight.w600, color: AppColors.primary)),
          ),
        ),
    ]),
  );
}

class _AllClearCard extends StatelessWidget {
  const _AllClearCard();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: AppColors.card, borderRadius: BorderRadius.circular(14),
        boxShadow: _kShadow),
    child: Row(children: [
      const Icon(Icons.check_circle_outline_rounded, size: 18,
          color: AppColors.success),
      const SizedBox(width: 10),
      Expanded(child: Text(context.l10n.alertsNothingNeedsAttentionSystem, style: TextStyle(fontSize: 13,
          color: AppColors.textSecondary))),
    ]),
  );
}

// ── Alert card (active or acknowledged) ──────────────────────────────────────
class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.onAcknowledge,
    required this.onResolve,
  });
  final AlertModel    alert;
  final VoidCallback? onAcknowledge;
  final VoidCallback  onResolve;

  @override
  Widget build(BuildContext context) {
    final meta  = _alertMeta(alert.alertType);
    final color = _statusColor(alert.status);
    final body  = _bodyText(alert);
    final relay = alert.alertType == AppConstants.alertMotorRelayOff;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _kShadow,
        border: Border.all(color: meta.color.withValues(alpha: 0.30)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
            Text(meta.title, style: TextStyle(fontSize: 14,
                fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            if (body != null) ...[
              const SizedBox(height: 2),
              Text(body, style: TextStyle(fontSize: 12.5, height: 1.35,
                  fontWeight: relay ? FontWeight.w700 : FontWeight.w400,
                  color: relay ? AppColors.critical
                               : AppColors.textSecondary)),
            ],
          ])),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${alert.timeApprox ? '\u2248 ' : ''}${_fmtTime(alert.createdAt)}',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            _StatusPill(status: alert.status, color: color),
          ]),
        ]),
        if (alert.level != null || alert.motorAmps != null) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 42),
            child: Row(children: [
              if (alert.level != null) ...[
                _InfoChip(Icons.water_drop_outlined, context.l10n.alertsLevel('${alert.level}'),
                    AppColors.forLevel(alert.level!)),
                const SizedBox(width: 8),
              ],
              if (alert.motorAmps != null)
                _InfoChip(Icons.bolt_outlined,
                    '${alert.motorAmps!.toStringAsFixed(1)} A',
                    AppColors.forCurrent(alert.motorAmps!)),
            ]),
          ),
        ],
        if (alert.acknowledgedAt != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 42),
            child: Row(children: [
              Icon(Icons.check_circle_outline, size: 12,
                  color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text(context.l10n.alertsAcknowledged(_fmtTime(alert.acknowledgedAt!)),
                  style: TextStyle(fontSize: 11,
                      color: AppColors.textSecondary)),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          if (onAcknowledge != null) ...[
            _ActionBtn(
              label: context.l10n.alertsAcknowledge,
              icon: Icons.check_outlined,
              color: AppColors.warning,
              onTap: onAcknowledge!,
            ),
            const SizedBox(width: 10),
          ],
          _ActionBtn(
            label: context.l10n.alertsResolve,
            icon: Icons.verified_outlined,
            color: AppColors.success,
            onTap: onResolve,
          ),
        ]),
        const SizedBox(height: 8),
        Text(context.l10n.alertsResolvingStopsHubBeeping,
            style: TextStyle(fontSize: 11, height: 1.35,
                color: AppColors.textSecondary)),
      ]),
    );
  }
}

// ── Earlier: resolved alerts as one-line rows, tap to open ───────────────────
class _EarlierList extends StatelessWidget {
  const _EarlierList({required this.alerts, required this.onClear});
  final List<AlertModel> alerts;
  final void Function(AlertModel) onClear;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
        color: AppColors.card, borderRadius: BorderRadius.circular(14),
        boxShadow: _kShadow),
    clipBehavior: Clip.antiAlias,
    child: Column(children: [
      for (var i = 0; i < alerts.length; i++) ...[
        if (i > 0) Divider(height: 1, color: AppColors.border),
        _EarlierRow(key: ValueKey(alerts[i].id), alert: alerts[i],
            onClear: onClear),
      ],
    ]),
  );
}

class _EarlierRow extends StatefulWidget {
  const _EarlierRow({super.key, required this.alert, required this.onClear});
  final AlertModel alert;
  final void Function(AlertModel) onClear;
  @override
  State<_EarlierRow> createState() => _EarlierRowState();
}

class _EarlierRowState extends State<_EarlierRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final a    = widget.alert;
    final meta = _alertMeta(a.alertType);
    final body = _bodyText(a);

    return InkWell(
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                  color: AppColors.cardSubtle, shape: BoxShape.circle),
              child: Icon(meta.icon, size: 14,
                  color: AppColors.textSecondary),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(meta.title, maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary))),
            const SizedBox(width: 8),
            Text(_fmtTime(a.createdAt), style: TextStyle(fontSize: 11,
                color: AppColors.textSecondary)),
            const SizedBox(width: 4),
            Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 18, color: AppColors.textSecondary),
          ]),
          if (_open) Padding(
            padding: const EdgeInsets.only(left: 38, top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              if (body != null) Text(body, style: TextStyle(fontSize: 12.5,
                  height: 1.35, color: AppColors.textSecondary)),
              if (a.level != null || a.motorAmps != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  if (a.level != null) ...[
                    _InfoChip(Icons.water_drop_outlined, context.l10n.alertsLevel('${a.level}'),
                        AppColors.forLevel(a.level!)),
                    const SizedBox(width: 8),
                  ],
                  if (a.motorAmps != null)
                    _InfoChip(Icons.bolt_outlined,
                        '${a.motorAmps!.toStringAsFixed(1)} A',
                        AppColors.forCurrent(a.motorAmps!)),
                ]),
              ],
              if (a.acknowledgedAt != null) ...[
                const SizedBox(height: 8),
                Text(context.l10n.alertsAcknowledged(_fmtTime(a.acknowledgedAt!)),
                    style: TextStyle(fontSize: 11,
                        color: AppColors.textSecondary)),
              ],
              if (a.resolvedAt != null) ...[
                const SizedBox(height: 2),
                Text(context.l10n.alertsResolvedAt(_fmtTime(a.resolvedAt!)),
                    style: const TextStyle(fontSize: 11,
                        color: AppColors.success)),
              ],
              const SizedBox(height: 6),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(0, 32)),
                onPressed: () => widget.onClear(a),
                icon: const Icon(Icons.close_rounded, size: 14),
                label: Text(context.l10n.clear, style: TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

String? _bodyText(AlertModel a) {
  if (a.alertType == AppConstants.alertMotorRelayOff) {
    return l10nNow.alertsHubHasSwitchedIts;
  }
  final m = a.message;
  return (m == null || m.isEmpty) ? null : localizeHubText(l10nNow, m);
}

_AlertMetaDef _alertMeta(String type) => switch (type) {
  AppConstants.alertCriticalLow    => _AlertMetaDef(
      Icons.warning_rounded,       l10nNow.alertsCriticalLowWater, AppColors.critical),
  AppConstants.alertMotorAutoStart => _AlertMetaDef(
      Icons.play_circle_outline,   l10nNow.alertsMotorAutoStarted, AppColors.warning),
  AppConstants.alertTankFull       => _AlertMetaDef(
      Icons.water_damage_outlined, l10nNow.alertsTankFull,          AppColors.success),
  AppConstants.alertDryRun         => _AlertMetaDef(
      Icons.error_outline_rounded, l10nNow.alertsDryRunDetected,  AppColors.critical),
  AppConstants.alertNodeOffline    => _AlertMetaDef(
      Icons.wifi_off_rounded,      l10nNow.alertsHubOffline,       AppColors.textDisabled),
  AppConstants.alertMotorOverload  => _AlertMetaDef(
      Icons.bolt_outlined,         l10nNow.alertsMotorOverload,    AppColors.critical),
  AppConstants.alertMotorRelayOff  => _AlertMetaDef(
      Icons.power_off_outlined,    l10nNow.alertsSwitchOffAtStarter, AppColors.critical),
  AppConstants.alertMotorFault     => _AlertMetaDef(
      Icons.report_problem_outlined, l10nNow.alertsMotorFault,     AppColors.critical),
  AppConstants.alertUgTankEmpty    => _AlertMetaDef(
      Icons.storage_outlined,      l10nNow.alertsUndergroundTankEmpty, AppColors.critical),
  AppConstants.alertSinglePhase    => _AlertMetaDef(
      Icons.flash_off_rounded,     l10nNow.alertsPhaseLostMotorStopped, AppColors.critical),
  AppConstants.alertImbalance      => _AlertMetaDef(
      Icons.balance_rounded,       l10nNow.alertsCurrentImbalance, AppColors.warning),
  AppConstants.alertCurrentDrift   => _AlertMetaDef(
      Icons.trending_up_rounded,   l10nNow.alertsRunningCurrentRising, AppColors.warning),
  AppConstants.alertShortCycling   => _AlertMetaDef(
      Icons.repeat_rounded,        l10nNow.alertsMotorStartingTooOften, AppColors.warning),
  _                                => _AlertMetaDef(
      Icons.notifications_outlined,l10nNow.alertsAlert,             AppColors.primary),
};

Color _statusColor(String s) => switch (s) {
  AppConstants.alertActive       => AppColors.critical,
  AppConstants.alertAcknowledged => AppColors.warning,
  AppConstants.alertResolved     => AppColors.success,
  _                              => AppColors.textDisabled,
};

String _fmtTime(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1)  return l10nNow.justNow;
  if (diff.inMinutes < 60) return l10nNow.minutesAgo(diff.inMinutes);
  if (diff.inHours   < 24) return l10nNow.hoursAgo(diff.inHours);
  if (diff.inDays    < 7)  return l10nNow.daysAgo(diff.inDays);
  return '${dt.day}/${dt.month}/${dt.year}';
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
    AppConstants.alertActive       => l10nNow.alertsBadgeActive,
    AppConstants.alertAcknowledged => l10nNow.alertsBadgeAcknowledged,
    AppConstants.alertResolved     => l10nNow.alertsBadgeResolved,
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
    Text(filter == 'active' ? context.l10n.alertsNoActiveAlerts : context.l10n.alertsNoAlertsYet,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
    const SizedBox(height: 6),
    Text(context.l10n.alertsSystemRunningNormally,
        style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
  ]));
}
