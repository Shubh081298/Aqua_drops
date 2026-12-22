import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../models/device_status_model.dart';
import '../providers/user_device_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/locale_controller.dart';

/// Motor health from the hub's current (CT) readings. Advice only: the hub
/// protects the motor on its own. Shows the verdict in plain words, how the
/// running current compares to this motor's normal, the phase balance (3-phase)
/// and a "Relearn normal current" button.
class MotorHealthCard extends StatefulWidget {
  const MotorHealthCard({super.key, required this.deviceId, required this.status});
  final String deviceId;
  final DeviceStatusModel status;

  @override
  State<MotorHealthCard> createState() => _MotorHealthCardState();
}

class _MotorHealthCardState extends State<MotorHealthCard> {
  bool _busy = false;

  DeviceStatusModel get s => widget.status;

  ({String label, Color color, IconData icon}) _verdict() {
    switch (s.motorHealth) {
      case AppConstants.healthGood:
        return (label: context.l10n.motorHealthHealthy, color: AppColors.success,
            icon: Icons.check_circle_rounded);
      case AppConstants.healthWatch:
        return (label: context.l10n.motorHealthKeepEye, color: AppColors.warning,
            icon: Icons.visibility_rounded);
      case AppConstants.healthService:
        return (label: context.l10n.motorHealthServiceSoon, color: AppColors.critical,
            icon: Icons.build_circle_rounded);
      default:
        return (label: context.l10n.motorHealthLearningMotor, color: AppColors.textDisabled,
            icon: Icons.hourglass_top_rounded);
    }
  }

  Future<void> _relearn() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.motorHealthRelearnNormalCurrent),
        content: Text(context.l10n.motorHealthUseAfterMotorPump),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.motorHealthRelearn)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final l = context.l10n;
    String msg = l.motorHealthSentHubWillRelearn;
    try {
      await resetMotorBaseline(widget.deviceId);
    } catch (e) {
      msg = l.couldNotSend('$e');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final v        = _verdict();
    final learning = s.motorHealth == AppConstants.healthUnknown;
    final vs       = s.runCurrentVsBaselinePct;
    final imb      = s.currentImbalancePct;
    final threePh  = s.motorPhases == 3;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(width: 1.2, color: AppColors.outline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.monitor_heart_outlined, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(context.l10n.motorHealthMotorHealthHeader, style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
              color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: v.color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(v.icon, size: 26, color: v.color)),
          const SizedBox(width: 12),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v.label, style: TextStyle(fontSize: 17,
                fontWeight: FontWeight.w800, color: v.color)),
            const SizedBox(height: 2),
            Text(
              learning
                  ? context.l10n.motorHealthLearned3GoodRuns('${s.baselineRunsLearned}')
                  : (s.motorHealthReason.isNotEmpty
                      ? s.motorHealthReason
                      : context.l10n.motorHealthMotorCurrentLooksNormal),
              style: TextStyle(fontSize: 12.5, height: 1.35,
                  color: AppColors.textSecondary)),
          ])),
        ]),

        if (!learning && s.baselineAmps != null) ...[
          const SizedBox(height: 16),
          _GaugeRow(
            label: context.l10n.motorHealthRunningCurrentVsNormal,
            valueText: vs == null ? '\u2014' : '${vs.round()}%',
            caption: context.l10n.motorHealthNormalMotor(s.baselineAmps!.toStringAsFixed(1)),
            fraction: vs == null ? null : (vs / 200).clamp(0.0, 1.0),
            marker: 0.5,           // 100% of normal sits in the middle
            color: vs == null ? AppColors.textDisabled
                : (vs >= 85 && vs <= 115) ? AppColors.success
                : (vs >= 70 && vs <= 130) ? AppColors.warning
                : AppColors.critical,
          ),
        ],
        if (threePh && !learning) ...[
          const SizedBox(height: 14),
          _GaugeRow(
            label: context.l10n.motorHealthPhaseBalance,
            valueText: imb == null ? '\u2014' : context.l10n.motorHealthOff(imb.toStringAsFixed(1)),
            caption: context.l10n.motorHealthUnder10GoodOver,
            fraction: imb == null ? null : (imb / 30).clamp(0.0, 1.0),
            color: imb == null ? AppColors.textDisabled
                : imb <= 10 ? AppColors.success
                : imb <= 20 ? AppColors.warning : AppColors.critical,
          ),
        ],

        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _busy ? null : _relearn,
            icon: _busy
                ? const SizedBox(width: 14, height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, size: 18),
            label: Text(context.l10n.motorHealthRelearnButton),
          ),
        ),
      ]),
    );
  }
}

class _GaugeRow extends StatelessWidget {
  const _GaugeRow({
    required this.label, required this.valueText, required this.caption,
    required this.fraction, required this.color, this.marker,
  });
  final String label, valueText, caption;
  final double? fraction;   // 0..1, null = no reading
  final double? marker;     // optional tick (0..1)
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 12.5,
            fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
        Text(valueText, style: TextStyle(fontSize: 13,
            fontWeight: FontWeight.w800, color: color)),
      ]),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return SizedBox(height: 10, child: Stack(children: [
          Container(decoration: BoxDecoration(
              color: AppColors.cardSubtle,
              borderRadius: BorderRadius.circular(6))),
          if (fraction != null)
            Container(width: w * fraction!, decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(6))),
          if (marker != null)
            Positioned(left: w * marker! - 1, top: 0, bottom: 0,
                child: Container(width: 2, color: AppColors.textSecondary
                    .withValues(alpha: 0.6))),
        ]));
      }),
      const SizedBox(height: 4),
      Text(caption, style: TextStyle(fontSize: 11,
          color: AppColors.textSecondary)),
    ]);
  }
}
