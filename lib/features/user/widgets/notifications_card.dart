import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../services/notification_service.dart';
import '../providers/notification_settings_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/locale_controller.dart';

/// Phone notifications for alerts only: a master switch, one switch per alert
/// type and a test button. Switches save at once (they are per user, not per
/// hub), so this block has no Save button.
class NotificationsCard extends ConsumerStatefulWidget {
  const NotificationsCard({super.key});

  @override
  ConsumerState<NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends ConsumerState<NotificationsCard> {
  bool _testing = false;

  static Map<String, (String, String)> get _labels => {
    AppConstants.alertCriticalLow:   (l10nNow.notifCriticalLowWater, l10nNow.notifTankAlmostEmpty),
    AppConstants.alertUgTankEmpty:   (l10nNow.notifUndergroundTankEmpty, l10nNow.notifNothingLeftPump),
    AppConstants.alertNodeOffline:   (l10nNow.notifHubOffline, l10nNow.notifHubStoppedReporting),
    AppConstants.alertMotorOverload: (l10nNow.notifMotorOverload, l10nNow.notifMotorDrawingTooMuch),
    AppConstants.alertMotorFault:    (l10nNow.notifMotorFault, l10nNow.notifMotorStoppedBecauseFault),
    AppConstants.alertMotorRelayOff: (l10nNow.notifRunningWithRelayOff, l10nNow.notifMotorStartedAtStarter),
    AppConstants.alertDryRun:        (l10nNow.notifDryRun, l10nNow.notifMotorRunningWithoutWater),
    AppConstants.alertSinglePhase:   (l10nNow.notifPhaseLost, l10nNow.notifOnePhaseMissingMotor),
    AppConstants.alertImbalance:     (l10nNow.notifCurrentImbalance, l10nNow.notifPhasesAreNotSharing),
    AppConstants.alertCurrentDrift:  (l10nNow.notifRunningCurrentRising, l10nNow.notifPumpBearingsMayNeed),
    AppConstants.alertShortCycling:  (l10nNow.notifStartingTooOften, l10nNow.notifMotorCyclingOff),
  };

  Future<void> _test() async {
    setState(() => _testing = true);
    final err = await NotificationService.sendTestNotification();
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ?? context.l10n.notifTestSentShouldArrive),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(notificationSettingsProvider).valueOrNull ??
        const NotificationSettings();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(width: 1.2, color: AppColors.outline),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.notifications_active_outlined, size: 14,
                color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(context.l10n.notifPhoneNotificationsHeader, style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
                color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: 4),
          Text(context.l10n.notifAlertsOnlyNormalActivity,
              style: TextStyle(fontSize: 12, height: 1.35,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.notifSendAlertsPhone,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            value: st.enabled,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => setNotifyEnabled(v),
          ),
          Divider(height: 1, color: AppColors.border),
          for (final type in AppConstants.pushAlertTypes)
            if (_labels.containsKey(type))
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(_labels[type]!.$1, style: TextStyle(fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: st.enabled
                        ? AppColors.textPrimary : AppColors.textDisabled)),
                subtitle: Text(_labels[type]!.$2, style: TextStyle(
                    fontSize: 11.5, color: AppColors.textSecondary)),
                value: st.isOn(type),
                activeTrackColor: AppColors.primary,
                onChanged: st.enabled ? (v) => setNotifyType(type, v) : null,
              ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _testing ? null : _test,
              icon: _testing
                  ? const SizedBox(width: 14, height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded, size: 16),
              label: Text(context.l10n.notifSendTestNotification),
            ),
          ),
        ]),
      ),
    );
  }
}
