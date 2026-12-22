import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../services/notification_service.dart';
import '../providers/notification_settings_provider.dart';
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

  static const Map<String, (String, String)> _labels = {
    AppConstants.alertCriticalLow:   ('Critical low water', 'Tank is almost empty'),
    AppConstants.alertUgTankEmpty:   ('Underground tank empty', 'Nothing left to pump'),
    AppConstants.alertNodeOffline:   ('Hub offline', 'Hub stopped reporting'),
    AppConstants.alertMotorOverload: ('Motor overload', 'Motor drawing too much current'),
    AppConstants.alertMotorFault:    ('Motor fault', 'Motor stopped because of a fault'),
    AppConstants.alertMotorRelayOff: ('Running with relay off', 'Motor started at the starter'),
    AppConstants.alertDryRun:        ('Dry run', 'Motor running without water'),
    AppConstants.alertSinglePhase:   ('Phase lost', 'One phase missing, motor stopped'),
    AppConstants.alertImbalance:     ('Current imbalance', 'Phases are not sharing the load'),
    AppConstants.alertCurrentDrift:  ('Running current rising', 'Pump or bearings may need service'),
    AppConstants.alertShortCycling:  ('Starting too often', 'Motor is cycling on and off'),
  };

  Future<void> _test() async {
    setState(() => _testing = true);
    final err = await NotificationService.sendTestNotification();
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ?? 'Test sent. It should arrive in a few seconds.'),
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
            Text('PHONE NOTIFICATIONS', style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
                color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: 4),
          Text('Alerts only. Normal activity like motor start or stop never '
              'sends a notification. These switches are for your account and '
              'save instantly.',
              style: TextStyle(fontSize: 12, height: 1.35,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text('Send alerts to this phone',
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
              label: const Text('Send test notification'),
            ),
          ),
        ]),
      ),
    );
  }
}
