import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../models/device_status_model.dart';
import '../../../models/history_entry_model.dart';
import '../../../models/link_test_model.dart';
import '../providers/history_provider.dart';
import '../providers/user_device_provider.dart';
import '../../../l10n/locale_controller.dart';

/// "Link check": the hub listens to its tank node for 60 s and reports how
/// many messages arrived, how strong and clean they were and how noisy the
/// air is. Plain verdict + tip, then a 24-hour signal line. Advice only: it
/// never changes motor control. Needs hub firmware 2.6.2 or newer.
class LinkCheckCard extends ConsumerStatefulWidget {
  const LinkCheckCard({super.key, required this.deviceId});
  final String deviceId;

  @override
  ConsumerState<LinkCheckCard> createState() => _LinkCheckCardState();
}

enum _Verdict { excellent, good, marginal, poor, silent }

class _LinkCheckCardState extends ConsumerState<LinkCheckCard> {
  bool    _busy  = false;
  String? _error;
  Timer?  _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// One-second redraw only while the check is running (countdown bar).
  void _syncTicker(bool running) {
    if (running && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  Future<void> _start() async {
    setState(() { _busy = true; _error = null; });
    try {
      final id = await startLinkTest(widget.deviceId);
      final done = await FirebaseFirestore.instance
          .collection(AppConstants.colDevices).doc(widget.deviceId)
          .collection(AppConstants.colCommands).doc(id)
          .snapshots()
          .firstWhere((d) => (d.data()?['status'] ?? 'pending') != 'pending')
          .timeout(const Duration(seconds: 20));
      if (done.data()?['status'] != AppConstants.cmdSucceeded) {
        final msg = (done.data()?['resultMessage'] as String?) ?? '';
        _error = _friendlyError(msg);
      }
    } on TimeoutException {
      _error = 'The hub did not answer. Is it online?';
    } catch (e) {
      _error = 'Could not send: $e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(String msg) {
    if (msg.isEmpty) return 'The hub could not start the check.';
    final old = msg.toLowerCase().contains('unknown command');
    return old
        ? 'The hub could not start the check: $msg. Update the hub firmware '
          '(2.6.2 or newer) in Settings, Hub Firmware.'
        : 'The hub could not start the check: $msg';
  }

  // ── Verdict ────────────────────────────────────────────────────────────────
  _Verdict _verdict(LinkTestModel t) {
    final r = t.reliabilityPct;
    if (r == null) return _Verdict.silent;
    if (t.packetsHeard == 0 || t.rssiAvg == null) return _Verdict.silent;
    final sig = DeviceStatusModel.signalQuality(t.rssiAvg!, t.snrAvg);
    if (_short(t)) {
      // Only a few messages expected: a % is too coarse, judge by all-or-not.
      final all = (t.packetsHeard ?? 0) >= (t.packetsExpected ?? 1);
      return (all && sig != AppConstants.signalWeak)
          ? _Verdict.good : _Verdict.marginal;
    }
    if (r >= 95 && sig == AppConstants.signalGood) return _Verdict.excellent;
    if (r >= 90 && sig != AppConstants.signalWeak) return _Verdict.good;
    if (r >= 70) return _Verdict.marginal;
    return _Verdict.poor;
  }

  /// A short test expects only a handful of messages (node reports every
  /// 10 s on mains, 20 s on battery), so a percentage would jump in big steps.
  bool _short(LinkTestModel t) => (t.packetsExpected ?? 99) < 4;

  /// More heard than expected is normal: the node also sends at once on every
  /// change. Never show "7 of 6" or above 100 %.
  bool _over(LinkTestModel t) =>
      t.packetsHeard != null && t.packetsExpected != null &&
      t.packetsHeard! > t.packetsExpected!;

  String _headline(LinkTestModel t) {
    final h = t.packetsHeard, e = t.packetsExpected;
    if (_short(t) && h != null && e != null) {
      return _over(t) ? '$h heard' : '$h of $e';
    }
    return '${t.reliabilityPct}%';
  }

  String _caption(LinkTestModel t) {
    final h = t.packetsHeard, e = t.packetsExpected;
    if (h == null || e == null) return 'of messages arrived';
    if (_over(t)) {
      return _short(t) ? 'messages, $e expected'
          : 'of messages arrived ($h heard, $e expected)';
    }
    return _short(t) ? 'messages arrived' : 'of messages arrived ($h of $e)';
  }

  ({String label, Color color, IconData icon}) _look(_Verdict v) => switch (v) {
    _Verdict.excellent => (label: 'Excellent link', color: AppColors.success,
        icon: Icons.check_circle_rounded),
    _Verdict.good      => (label: 'Good link', color: AppColors.success,
        icon: Icons.check_circle_outline_rounded),
    _Verdict.marginal  => (label: 'Marginal link', color: AppColors.warning,
        icon: Icons.warning_amber_rounded),
    _Verdict.poor      => (label: 'Poor link', color: AppColors.critical,
        icon: Icons.error_outline_rounded),
    _Verdict.silent    => (label: 'Node not heard', color: AppColors.critical,
        icon: Icons.signal_cellular_off_rounded),
  };

  String _tip(_Verdict v, LinkTestModel t) {
    final noisy = (t.noiseFloorDbm ?? -120) > -95;
    final garbled = (t.badFrames ?? 0) > 3;
    final quick = _short(t) && v != _Verdict.silent
        ? ' This was a quick check. Run it again to be sure.' : '';
    final extra = (noisy || garbled)
        ? ' The air is noisy here. Keep the hub and node away from routers, '
          'inverters and motors.'
        : '';
    switch (v) {
      case _Verdict.excellent:
        return 'The link is strong. Nothing to do.';
      case _Verdict.good:
        return 'The link is healthy.$extra$quick';
      case _Verdict.marginal:
        return 'The link works but loses some messages. Raise the node antenna '
            'or move the hub nearer to a window.$extra$quick';
      case _Verdict.poor:
        return 'Many messages are being lost. Move the hub or the node closer, '
            'and keep the antennas upright and clear of metal.$extra';
      case _Verdict.silent:
        return 'The hub heard nothing from the node. Check the node has power '
            'and is paired, then run the check again.';
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final test   = ref.watch(linkTestProvider(widget.deviceId)).valueOrNull
        ?? const LinkTestModel();
    final status = ref.watch(deviceStatusProvider(widget.deviceId)).valueOrNull;
    final online = status?.isOnline ?? false;

    // A "running" doc that never finished (hub restarted) is treated as idle.
    final left = test.secondsLeft();
    final staleRun = test.isRunning && test.startedAt != null &&
        DateTime.now().difference(test.startedAt!).inSeconds >
            test.windowSeconds + 30;
    final running = test.isRunning && !staleRun;
    _syncTicker(running);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(width: 1.2, color: AppColors.outline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.network_check_rounded, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text('LINK CHECK', style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
              color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 10),
        Text('Test the radio link between the hub and the tank node. '
            'It takes under a minute and does not affect the motor.',
            style: TextStyle(fontSize: 12.5, height: 1.35,
                color: AppColors.textSecondary)),
        const SizedBox(height: 12),

        if (running) _runningBox(left ?? 0, test.windowSeconds)
        else ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10))),
            onPressed: (!online || _busy) ? null : _start,
            icon: _busy
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2,
                        color: Colors.white))
                : const Icon(Icons.play_arrow_rounded, size: 20),
            label: Text(test.isDone ? 'Run again' : 'Run link check',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          if (!online) ...[
            const SizedBox(height: 6),
            Text('The hub must be online to run the check.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ],

        if (_error != null) ...[
          const SizedBox(height: 10),
          _notice(_error!, AppColors.critical, Icons.error_outline_rounded),
        ],
        if (staleRun && !running) ...[
          const SizedBox(height: 10),
          _notice('The last check did not finish. Run it again.',
              AppColors.warning, Icons.info_outline_rounded),
        ],
        if (test.state == AppConstants.linkRefused && !running) ...[
          const SizedBox(height: 10),
          _notice(test.reason.isEmpty
              ? 'The hub could not run the check right now. Try again in a minute.'
              : 'The hub could not run the check: ${test.reason}',
              AppColors.warning, Icons.info_outline_rounded),
        ],

        if (test.isDone && !running) _result(test),

        const SizedBox(height: 16),
        _history(),
      ]),
    );
  }

  Widget _runningBox(int left, int total) {
    final frac  = ((total - left) / (total <= 0 ? 60 : total)).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          minHeight: 8, value: frac,
          color: AppColors.secondary, backgroundColor: AppColors.cardSubtle)),
      const SizedBox(height: 8),
      Text(left > 0 ? 'Listening to the node, $left s left. '
              'Keep the node powered and in place.'
                    : 'Finishing up\u2026',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
    ]);
  }

  Widget _notice(String text, Color color, IconData icon) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(fontSize: 12.5,
          height: 1.35, color: AppColors.textPrimary))),
    ]),
  );

  // ── Result ────────────────────────────────────────────────────────────────
  Widget _result(LinkTestModel t) {
    final v    = _verdict(t);
    final look = _look(v);
    final r    = t.reliabilityPct;
    final noise = t.noiseFloorDbm;
    final noiseWord = noise == null ? null
        : noise <= -105 ? 'quiet' : noise <= -95 ? 'normal' : 'noisy';
    final noiseColor = noiseWord == 'noisy' ? AppColors.warning
        : AppColors.textSecondary;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Divider(height: 1, color: AppColors.border),
      const SizedBox(height: 14),
      Row(children: [
        Icon(look.icon, size: 22, color: look.color),
        const SizedBox(width: 8),
        Expanded(child: Text(look.label, style: TextStyle(fontSize: 17,
            fontWeight: FontWeight.w800, color: look.color))),
        if (t.endedAt != null)
          Text(_when(t.endedAt!), style: TextStyle(fontSize: 11,
              color: AppColors.textSecondary)),
      ]),
      if (r != null) ...[
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic, children: [
          Text(_headline(t), style: TextStyle(fontSize: 26,
              fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(width: 8),
          Expanded(child: Text(_caption(t),
              style: TextStyle(fontSize: 12.5,
                  color: AppColors.textSecondary))),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            minHeight: 8, value: r / 100,
            color: look.color, backgroundColor: AppColors.cardSubtle)),
      ],
      const SizedBox(height: 12),
      if (t.rssiAvg != null)
        _row('Signal strength', '${t.rssiAvg} dBm',
            sub: (t.rssiMin != null && t.rssiMax != null)
                ? '(${t.rssiMin} to ${t.rssiMax})' : null),
      if (t.snrAvg != null)
        _row('Signal quality', '${_dec(t.snrAvg!)} dB'),
      if (noise != null)
        _row('Background noise', '$noise dBm',
            sub: noiseWord, subColor: noiseColor),
      if (t.badFrames != null)
        _row('Garbled messages', '${t.badFrames}'),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.cardSubtle,
            borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lightbulb_outline_rounded, size: 16,
              color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(child: Text(_tip(v, t), style: TextStyle(fontSize: 12.5,
              height: 1.4, color: AppColors.textSecondary))),
        ]),
      ),
    ]);
  }

  Widget _row(String label, String value, {String? sub, Color? subColor}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13,
              color: AppColors.textSecondary))),
          Text(value, style: TextStyle(fontSize: 13,
              fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (sub != null) ...[
            const SizedBox(width: 6),
            Text(sub, style: TextStyle(fontSize: 12,
                color: subColor ?? AppColors.textSecondary)),
          ],
        ]),
      );

  // ── 24-hour signal line ───────────────────────────────────────────────────
  Widget _history() {
    final hist = ref.watch(deviceHistoryProvider(
        (deviceId: widget.deviceId, range: HistoryRange.h24)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Node signal over time', style: TextStyle(fontSize: 12.5,
          fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      const SizedBox(height: 8),
      hist.when(
        loading: () => const SizedBox(height: 90,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        error: (_, _) => Text('Could not load the signal history.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        data: (rows) {
          final pts = rows.where((e) => e.nodeRssi != null).toList();
          if (pts.length < 2) {
            return Text('Not enough readings yet. The line appears after the '
                'hub has been running firmware 2.6.2 for a while.',
                style: TextStyle(fontSize: 12, height: 1.35,
                    color: AppColors.textSecondary));
          }
          final now   = DateTime.now();
          // Show only the time we have data for (min 1 h, max 24 h), so a
          // few hours of readings fill the chart instead of a thin sliver.
          var span = now.difference(pts.first.timestamp);
          if (span < const Duration(hours: 1)) span = const Duration(hours: 1);
          if (span > const Duration(hours: 24)) span = const Duration(hours: 24);
          final spanH = span.inMinutes / 60.0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
            height: 110,
            child: CustomPaint(
              size: Size.infinite,
              painter: _SignalLinePainter(
                entries: rows,
                now: now,
                span: span,
                line: AppColors.primary,
                good: AppColors.success,
                ok: AppColors.warning,
                weak: AppColors.critical,
                label: AppColors.textSecondary,
              ),
            ),
            ),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(spanH >= 23.5 ? '24 h ago'
                  : '${spanH.toStringAsFixed(spanH % 1 == 0 ? 0 : 1)} h ago',
                  style: TextStyle(fontSize: 10.5,
                      color: AppColors.textSecondary)),
              Text('now', style: TextStyle(fontSize: 10.5,
                  color: AppColors.textSecondary)),
            ]),
          ]);
        },
      ),
    ]);
  }

  static String _dec(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String _when(DateTime d) {
    final t = d.toLocal(), n = DateTime.now();
    String two(int x) => x.toString().padLeft(2, '0');
    final hm = '${two(t.hour)}:${two(t.minute)}';
    final today = t.year == n.year && t.month == n.month && t.day == n.day;
    return today ? 'Today $hm' : '${t.day} ${_months[t.month - 1]} $hm';
  }
}

/// Signal over 24 h on a -120..-60 dBm scale with green / amber / red bands
/// that match the rating thresholds. The line breaks where the node was not
/// heard.
class _SignalLinePainter extends CustomPainter {
  _SignalLinePainter({
    required this.entries, required this.now, required this.span,
    required this.line,
    required this.good, required this.ok, required this.weak,
    required this.label,
  });
  final List<HistoryEntryModel> entries;
  final DateTime now;
  final Duration span;
  final Color line, good, ok, weak, label;

  static const double _top = -60, _bottom = -120;

  @override
  void paint(Canvas canvas, Size size) {
    double y(num dbm) =>
        size.height * ((_top - dbm.clamp(_bottom, _top)) / (_top - _bottom));

    // Bands: good >= -90, ok -105..-90, weak below.
    void band(double from, double to, Color c) => canvas.drawRect(
        Rect.fromLTRB(0, y(from), size.width, y(to)),
        Paint()..color = c.withValues(alpha: 0.12));
    band(_top, -90, good);
    band(-90, -105, ok);
    band(-105, _bottom, weak);

    // Band names sit just inside the top of each band (inside the chart).
    void text(String s, double topDbm, Color c) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: 10,
            fontWeight: FontWeight.w600, color: c)),
        textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(4, y(topDbm) + 2));
    }
    text('Good', _top, good);
    text('OK', -90, ok);
    text('Weak', -105, weak);

    final start = now.subtract(span);
    final spanSec = span.inSeconds <= 0 ? 1 : span.inSeconds;
    double x(DateTime t) =>
        size.width * (t.difference(start).inSeconds / spanSec);

    final paint = Paint()
      ..color = line ..style = PaintingStyle.stroke
      ..strokeWidth = 2 ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    Path? seg;
    DateTime? last;
    void flush() {
      if (seg != null) canvas.drawPath(seg!, paint);
      seg = null;
    }
    for (final e in entries) {
      if (e.nodeRssi == null) { flush(); last = null; continue; }
      final p = Offset(x(e.timestamp).clamp(0, size.width).toDouble(),
          y(e.nodeRssi!));
      // A gap of more than 20 min also breaks the line.
      if (last != null && e.timestamp.difference(last).inMinutes > 20) flush();
      if (seg == null) {
        seg = Path()..moveTo(p.dx, p.dy);
      } else {
        seg!.lineTo(p.dx, p.dy);
      }
      canvas.drawCircle(p, 2.2, Paint()..color = line);   // every reading
      last = e.timestamp;
    }
    flush();
  }

  @override
  bool shouldRepaint(covariant _SignalLinePainter old) =>
      old.entries != entries || old.line != line || old.now != now ||
      old.span != span;
}
