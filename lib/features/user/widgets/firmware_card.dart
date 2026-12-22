import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../models/device_status_model.dart';
import '../../../models/firmware_release_model.dart';
import '../providers/user_device_provider.dart';
import '../../../l10n/l10n.dart';

/// Hub firmware: current version, "update available" with release notes,
/// confirm → Update, live progress, and the final result.
/// Only sends the existing ota_update command; the hub does the real work.
class FirmwareCard extends ConsumerStatefulWidget {
  const FirmwareCard({super.key, required this.deviceId});
  final String deviceId;

  @override
  ConsumerState<FirmwareCard> createState() => _FirmwareCardState();
}

class _FirmwareCardState extends ConsumerState<FirmwareCard> {
  String? _commandId;     // the ota_update command just sent
  bool _sending = false;

  @override
  Widget build(BuildContext context) {
    final status  = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final release = ref.watch(latestFirmwareProvider).valueOrNull;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(width: 1.2, color: AppColors.outline),
      ),
      child: status == null
          ? Text(context.l10n.firmwareWaitingHub,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
          : _body(status, release),
    );
  }

  Widget _body(DeviceStatusModel s, FirmwareRelease? release) {
    final current = s.firmwareVersion;
    final busy    = OtaState.isBusy(s.otaState);
    final hasUpdate =
        release != null && current.isNotEmpty && release.isNewerThan(current);
    final motorOn = s.motorState == AppConstants.motorRunning ||
        s.motorState == AppConstants.motorRequested;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.system_update_alt_rounded, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(
            current.isEmpty ? context.l10n.firmwareFirmwareVersionUnknown : context.l10n.firmwareVersionLabel(current),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                color: AppColors.textPrimary))),
        if (!busy && !hasUpdate && current.isNotEmpty)
          _chip(context.l10n.firmwareUpToDate, AppColors.success),
      ]),

      if (busy) ..._progress(s)
      else ...[
        _result(s),
        if (hasUpdate) ..._available(s, release, motorOn),
        if (!hasUpdate && release == null)
          _hint(context.l10n.firmwareNoUpdateAvailableRight),
      ],
      if (_commandId != null && !busy) _commandResult(),
    ]);
  }

  // ── Update available ──────────────────────────────────────────────────────
  List<Widget> _available(
      DeviceStatusModel s, FirmwareRelease r, bool motorOn) {
    final offline = s.isStale;
    final reason = offline
        ? context.l10n.hubIsOffline
        : motorOn ? context.l10n.firmwareMotorRunningStopFirst : null;
    return [
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.new_releases_outlined, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(context.l10n.firmwareUpdateAvailable(r.version),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                    color: AppColors.primary)),
          ]),
          if (r.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(r.notes.trim(),
                style: TextStyle(fontSize: 12, height: 1.4,
                    color: AppColors.textPrimary)),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: (reason != null || _sending) ? null : () => _confirm(r),
          icon: _sending
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(_sending ? context.l10n.firmwareStarting : context.l10n.firmwareUpdateToButton(r.version),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
      if (reason != null) _hint(reason),
    ];
  }

  // ── Progress ──────────────────────────────────────────────────────────────
  List<Widget> _progress(DeviceStatusModel s) {
    final steps = [
      (OtaState.downloading, context.l10n.firmwareDownloading),
      (OtaState.installing,  context.l10n.firmwareInstalling),
      (OtaState.rebooting,   context.l10n.firmwareRestarting),
      (OtaState.verifying,   context.l10n.firmwareChecking),
    ];
    final idx = steps.indexWhere((e) => e.$1 == s.otaState);
    final downloading = s.otaState == OtaState.downloading;
    return [
      const SizedBox(height: 14),
      Text(s.otaTargetVersion.isEmpty
              ? context.l10n.firmwareUpdatingHub
              : context.l10n.firmwareUpdatingTo(s.otaTargetVersion),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          minHeight: 8,
          value: downloading ? (s.otaProgress.clamp(0, 100) / 100) : null,
          color: AppColors.primary,
          backgroundColor: AppColors.border,
        ),
      ),
      const SizedBox(height: 6),
      Text(downloading ? '${s.otaProgress}%' : context.l10n.firmwarePleaseWait,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      Row(children: [
        for (int i = 0; i < steps.length; i++)
          Expanded(child: Column(children: [
            Icon(
              i < idx ? Icons.check_circle_rounded
                  : i == idx ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: i <= idx ? AppColors.primary : AppColors.textDisabled),
            const SizedBox(height: 4),
            Text(steps[i].$2,
                style: TextStyle(fontSize: 10,
                    fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500,
                    color: i <= idx
                        ? AppColors.textPrimary : AppColors.textDisabled)),
          ])),
      ]),
      const SizedBox(height: 8),
      _hint(context.l10n.firmwareKeepHubPoweredMotor),
    ];
  }

  // ── Final result (success / failed / rolled back) ────────────────────────
  Widget _result(DeviceStatusModel s) {
    final (String?, IconData, Color) r = switch (s.otaState) {
      OtaState.success => (
          context.l10n.firmwareUpdatedTo(s.otaTargetVersion.isEmpty ? s.firmwareVersion : s.otaTargetVersion),
          Icons.check_circle_outline_rounded, AppColors.success),
      OtaState.failed => (
          context.l10n.firmwareUpdateFailedOldFirmware,
          Icons.error_outline_rounded, AppColors.critical),
      OtaState.rolledBack => (
          context.l10n.firmwareUpdateRolledBackPrevious,
          Icons.restore_rounded, AppColors.warning),
      _ => (null, Icons.info_outline, AppColors.textSecondary),
    };
    if (r.$1 == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: r.$3.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: r.$3.withValues(alpha: 0.35)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(r.$2, size: 18, color: r.$3),
          const SizedBox(width: 8),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.$1!, style: TextStyle(fontSize: 13,
                fontWeight: FontWeight.w700, color: r.$3)),
            if (s.otaMessage.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(s.otaMessage.trim(), style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
              ),
          ])),
        ]),
      ),
    );
  }

  // The hub refuses some updates straight away (motor running, same version…)
  Widget _commandResult() {
    final async = ref.watch(commandStatusProvider(
        (deviceId: widget.deviceId, commandId: _commandId!)));
    final data = async.valueOrNull;
    if (data == null) return const SizedBox.shrink();
    final st = data['status'] as String? ?? '';
    if (st == AppConstants.cmdFailed) {
      final msg = (data['resultMessage'] as String?)?.trim();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, size: 15,
              color: AppColors.critical),
          const SizedBox(width: 6),
          Expanded(child: Text(
              msg == null || msg.isEmpty ? context.l10n.firmwareHubCouldNotStart : msg,
              style: const TextStyle(fontSize: 12, color: AppColors.critical))),
        ]),
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _confirm(FirmwareRelease r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(context.l10n.firmwareUpdateConfirmTitle(r.version),
            style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
            context.l10n.firmwareHubWillDownloadInstall),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.no)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.l10n.firmwareYesUpdate)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final id = await sendMotorCommand(widget.deviceId, AppConstants.cmdOtaUpdate);
      if (mounted) setState(() => _commandId = id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.l10n.errorWithDetails('$e')),
            backgroundColor: AppColors.critical,
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _chip(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: c.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, color: c)),
      );

  Widget _hint(String t) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(t, style: TextStyle(
            fontSize: 12, color: AppColors.textSecondary)),
      );
}
