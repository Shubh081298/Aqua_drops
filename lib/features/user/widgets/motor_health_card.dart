import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../models/device_status_model.dart';
import '../providers/user_device_provider.dart';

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
        return (label: 'Healthy', color: AppColors.success,
            icon: Icons.check_circle_rounded);
      case AppConstants.healthWatch:
        return (label: 'Keep an eye on it', color: AppColors.warning,
            icon: Icons.visibility_rounded);
      case AppConstants.healthService:
        return (label: 'Service soon', color: AppColors.critical,
            icon: Icons.build_circle_rounded);
      default:
        return (label: 'Learning your motor', color: AppColors.textDisabled,
            icon: Icons.hourglass_top_rounded);
    }
  }

  Future<void> _relearn() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Relearn normal current?'),
        content: const Text('Use this after the motor or pump was repaired or '
            'replaced. The hub forgets what it learned and learns the normal '
            'current again over the next few runs. Motor health shows '
            '"Learning" until then.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Relearn')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    String msg = 'Sent. The hub will relearn over the next runs.';
    try {
      await resetMotorBaseline(widget.deviceId);
    } catch (e) {
      msg = 'Could not send: $e';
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
          Text('MOTOR HEALTH', style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, letterSpacing: 1.0,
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
                  ? 'Learned ${s.baselineRunsLearned} of 3 good runs. '
                    'Health appears after a few normal runs.'
                  : (s.motorHealthReason.isNotEmpty
                      ? s.motorHealthReason
                      : 'Motor current looks normal.'),
              style: TextStyle(fontSize: 12.5, height: 1.35,
                  color: AppColors.textSecondary)),
          ])),
        ]),

        if (!learning && s.baselineAmps != null) ...[
          const SizedBox(height: 16),
          _GaugeRow(
            label: 'Running current vs normal',
            valueText: vs == null ? '\u2014' : '${vs.round()}%',
            caption: 'Normal for this motor: '
                '${s.baselineAmps!.toStringAsFixed(1)} A',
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
            label: 'Phase balance',
            valueText: imb == null ? '\u2014' : '${imb.toStringAsFixed(1)}% off',
            caption: 'Under 10% is good. Over 20% needs a check.',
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
            label: const Text('Relearn normal current'),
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
