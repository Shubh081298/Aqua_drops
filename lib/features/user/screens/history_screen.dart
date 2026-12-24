import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/history_provider.dart';
import '../providers/user_device_provider.dart';
import '../providers/water_usage.dart';
import '../../../models/history_entry_model.dart';
import '../../../models/motor_log_model.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/locale_controller.dart';

Color get _kBg => AppColors.background;
const _kShadow  = [
  BoxShadow(color: Color(0x0A172B4D), blurRadius: 12, offset: Offset(0, 4)),
  BoxShadow(color: Color(0x06172B4D), blurRadius:  4, offset: Offset(0, 1)),
];

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range    = ref.watch(historyRangeProvider);
    final histAsync = ref.watch(
        deviceHistoryProvider((deviceId: deviceId, range: range)));

    return Container(
      color: _kBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // Header + range picker
          Row(children: [
            Text(context.l10n.navHistory, style: TextStyle(fontSize: 20,
                fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                letterSpacing: ls(-0.4))),
            const Spacer(),
            _RangePicker(
              selected: range,
              onChanged: (r) {
                ref.read(historyRangeProvider.notifier).state = r;
                ref.invalidate(deviceHistoryProvider);
              },
            ),
          ]),
          const SizedBox(height: 14),

          histAsync.when(
            loading: () => SizedBox(height: 300,
                child: Center(child: CircularProgressIndicator(
                    color: AppColors.primary))),
            error: (e, _) => _ErrorCard(message: e.toString()),
            data: (entries) => entries.isEmpty
                ? _EmptyCard(range: range)
                : _HistoryContent(
                    entries: entries, range: range, deviceId: deviceId),
          ),
        ],
      ),
    );
  }
}

// ── Range picker ──────────────────────────────────────────────────────────────
class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.selected, required this.onChanged});
  final HistoryRange selected;
  final ValueChanged<HistoryRange> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        boxShadow: _kShadow),
    child: Row(mainAxisSize: MainAxisSize.min, children:
        HistoryRange.values.map((r) {
      final sel = r == selected;
      return GestureDetector(
        onTap: () => onChanged(r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(r.label, style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700,
              color: sel ? Colors.white : AppColors.textSecondary)),
        ),
      );
    }).toList()),
  );
}

// ── Main content ──────────────────────────────────────────────────────────────
class _HistoryContent extends StatelessWidget {
  const _HistoryContent({
    required this.entries,
    required this.range,
    required this.deviceId,
  });
  final List<HistoryEntryModel> entries;
  final HistoryRange range;
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    final validEntries = entries.where((e) => e.isValid).toList();
    if (validEntries.isEmpty) return _EmptyCard(range: range);

    final minLevel = validEntries.map((e) => e.waterLevelPercent).reduce(
        (a, b) => a < b ? a : b);
    final maxLevel = validEntries.map((e) => e.waterLevelPercent).reduce(
        (a, b) => a > b ? a : b);
    final avgLevel = validEntries.isEmpty ? 0
        : (validEntries.map((e) => e.waterLevelPercent)
            .reduce((a, b) => a + b) / validEntries.length).round();

    final motorRuns = _countMotorRuns(entries);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Stat chips
      Row(children: [
        Expanded(child: _StatChip(label: context.l10n.historyMinLevel, value: '$minLevel%',
            color: AppColors.critical)),
        const SizedBox(width: 10),
        Expanded(child: _StatChip(label: context.l10n.historyAvgLevel, value: '$avgLevel%',
            color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: _StatChip(label: context.l10n.historyMaxLevel, value: '$maxLevel%',
            color: AppColors.success)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _StatChip(label: context.l10n.historyReadings, value: '${validEntries.length}',
            color: AppColors.info)),
        const SizedBox(width: 10),
        Expanded(child: _StatChip(label: context.l10n.historyMotorRuns, value: '$motorRuns',
            color: AppColors.warning)),
        const SizedBox(width: 10),
        Expanded(child: _StatChip(label: context.l10n.historyPeriod, value: range.label,
            color: AppColors.textSecondary)),
      ]),

      const SizedBox(height: 14),

      // Water used per day (own 7-day query)
      _WaterPerDayCard(deviceId: deviceId),

      const SizedBox(height: 14),

      // Level chart card
      _LevelChartCard(entries: validEntries, range: range),

      const SizedBox(height: 14),

      // Motor activity card
      _MotorActivityCard(entries: entries),

      const SizedBox(height: 14),

      // Motor runs log
      _MotorRunsCard(deviceId: deviceId),

      const SizedBox(height: 14),

      // Recent readings table
      _ReadingsTable(entries: entries.reversed.take(50).toList()),
    ]);
  }

  int _countMotorRuns(List<HistoryEntryModel> entries) {
    int runs = 0;
    bool wasRunning = false;
    for (final e in entries) {
      final running = e.motorState == AppConstants.motorRunning ||
          e.motorState == AppConstants.motorRequested;
      if (running && !wasRunning) runs++;
      wasRunning = running;
    }
    return runs;
  }
}

// ── Water used per day (estimated from the level history) ────────────────────
class _WaterPerDayCard extends ConsumerWidget {
  const _WaterPerDayCard({required this.deviceId});
  final String deviceId;


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(waterWeekHistoryProvider(deviceId)).valueOrNull;
    final cap  = ref.watch(deviceConfigProvider(deviceId))
        .valueOrNull?.tankCapacityLitres ?? 0;
    final days = rows == null ? <DayUsage>[] : computeDailyUsage(rows);
    final unit = cap > 0 ? 'L' : '%';
    int amount(DayUsage d) =>
        cap > 0 ? WaterUsage.litres(d.usedPct, cap) : d.usedPct;
    String fmt(int v) => v >= 1000
        ? '${v ~/ 1000},${(v % 1000).toString().padLeft(3, '0')}' : '$v';

    final shown = days.where((d) => d.hasData).toList();
    // Average over finished days; today is partial so it is left out when
    // there is anything else to average.
    final finished = shown.where((d) => d.day != days.last.day).toList();
    final base = finished.isNotEmpty ? finished : shown;
    final avg = base.isEmpty
        ? null
        : (base.map(amount).reduce((a, b) => a + b) / base.length).round();
    final peakAmt = days.isEmpty ? 0 : days.map(amount).reduce(math.max);

    return Container(
      decoration: BoxDecoration(color: AppColors.card,
          borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.water_drop_outlined, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(context.l10n.historyWaterUsedPerDayHeader, style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, letterSpacing: ls(1.0),
              color: AppColors.textSecondary)),
          const Spacer(),
          Text(context.l10n.historyLast7Days, style: TextStyle(fontSize: 10,
              color: AppColors.textDisabled)),
        ]),
        const SizedBox(height: 8),
        if (rows == null)
          SizedBox(height: 60, child: Center(child: Text(context.l10n.historyLoading,
              style: TextStyle(fontSize: 12,
                  color: AppColors.textDisabled))))
        else if (shown.isEmpty)
          SizedBox(height: 60, child: Center(child: Text(context.l10n.noReadingsYet,
              style: TextStyle(fontSize: 12,
                  color: AppColors.textDisabled))))
        else ...[
          Text.rich(TextSpan(children: [
            TextSpan(text: avg == null ? '\u2014' : fmt(avg),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary)),
            TextSpan(text: context.l10n.historyAveragePerDay(unit),
                style: TextStyle(fontSize: 12,
                    color: AppColors.textSecondary)),
          ])),
          const SizedBox(height: 10),
          SizedBox(height: 96, child: Row(
              crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: Column(
                  mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(days[i].hasData ? fmt(amount(days[i])) : '\u2014',
                    style: TextStyle(fontSize: 9,
                        color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Container(
                  height: peakAmt <= 0 || !days[i].hasData
                      ? 2.0
                      : math.max(2.0, 64.0 * amount(days[i]) / peakAmt),
                  decoration: BoxDecoration(
                    color: i == days.length - 1
                        ? AppColors.secondary
                        : AppColors.secondary.withValues(alpha: 0.55),
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4))),
                ),
              ])),
            ],
          ])),
          const SizedBox(height: 4),
          Row(children: [
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: Text(
                  i == days.length - 1 ? context.l10n.historyToday
                      : appDateFormat((l) => DateFormat.E(l)).format(days[i].day),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9,
                      color: AppColors.textDisabled))),
            ],
          ]),
        ],
        const SizedBox(height: 6),
        Text(context.l10n.historyLogicBasedConsumptionEstimate,
            style: TextStyle(fontSize: 10, height: 1.3,
                color: AppColors.textDisabled)),
      ]),
    );
  }
}

// ── Level chart ───────────────────────────────────────────────────────────────
class _LevelChartCard extends StatelessWidget {
  const _LevelChartCard({required this.entries, required this.range});
  final List<HistoryEntryModel> entries;
  final HistoryRange range;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();

    final first = entries.first.timestamp;
    final spots = entries.asMap().entries.map((e) {
      final mins = e.value.timestamp.difference(first).inMinutes.toDouble();
      return FlSpot(mins, e.value.waterLevelPercent.toDouble());
    }).toList();

    return Container(
      decoration: BoxDecoration(color: AppColors.card,
          borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.show_chart_rounded, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(context.l10n.historyWaterLevelTrendHeader,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary, letterSpacing: ls(1.0))),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 180,
          child: LineChart(LineChartData(
            minY: 0, maxY: 100,
            clipData: const FlClipData.all(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 25,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(
                showTitles: true, reservedSize: 32, interval: 25,
                getTitlesWidget: (v, _) => Text('${v.toInt()}%',
                    style: TextStyle(fontSize: 9,
                        color: AppColors.textSecondary)),
              )),
              bottomTitles: AxisTitles(sideTitles: SideTitles(
                showTitles: true, reservedSize: 20,
                getTitlesWidget: (v, _) {
                  final dt = first.add(Duration(minutes: v.toInt()));
                  return Text(_fmtAxis(dt, range),
                      style: TextStyle(fontSize: 8,
                          color: AppColors.textSecondary));
                },
                interval: _axisInterval(range),
              )),
              rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true, curveSmoothness: 0.3,
                color: AppColors.primary, barWidth: 2.5,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [
                      AppColors.primary.withValues(alpha: 0.18),
                      AppColors.primary.withValues(alpha: 0.02),
                    ],
                  ),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFF1E3A5F),
                getTooltipItems: (spots) => spots.map((s) =>
                    LineTooltipItem('${s.y.toInt()}%',
                        const TextStyle(color: Colors.white,
                            fontWeight: FontWeight.bold, fontSize: 12))).toList(),
              ),
            ),
          )),
        ),
      ]),
    );
  }

  double _axisInterval(HistoryRange r) => switch (r) {
    HistoryRange.h24 => 180,   // every 3h in minutes
    HistoryRange.d7  => 1440,  // every 1d in minutes
    HistoryRange.d30 => 7200,  // every 5d in minutes
  };

  String _fmtAxis(DateTime dt, HistoryRange r) => switch (r) {
    HistoryRange.h24 => '${dt.hour.toString().padLeft(2,'0')}:00',
    HistoryRange.d7  => appDateFormat((l) => DateFormat.E(l)).format(dt),
    HistoryRange.d30 => '${dt.day}/${dt.month}',
  };
}


// ── Motor activity bar chart ───────────────────────────────────────────────────
class _MotorActivityCard extends StatelessWidget {
  const _MotorActivityCard({required this.entries});
  final List<HistoryEntryModel> entries;

  @override
  Widget build(BuildContext context) {
    // Group by hour: count how many readings had motor running
    final Map<int, int> runningByHour = {};
    final Map<int, int> totalByHour   = {};

    for (final e in entries) {
      final h = e.timestamp.hour;
      totalByHour[h]   = (totalByHour[h]   ?? 0) + 1;
      if (e.motorState == AppConstants.motorRunning ||
          e.motorState == AppConstants.motorRequested) {
        runningByHour[h] = (runningByHour[h] ?? 0) + 1;
      }
    }

    final hours = List.generate(24, (i) => i);
    final barGroups = hours.map((h) {
      final total   = totalByHour[h]   ?? 0;
      final running = runningByHour[h] ?? 0;
      final pct = total == 0 ? 0.0 : (running / total * 100);
      return BarChartGroupData(x: h, barRods: [
        BarChartRodData(
          toY: pct,
          color: pct > 0 ? AppColors.success : AppColors.border,
          width: 8, borderRadius: const BorderRadius.vertical(
              top: Radius.circular(3))),
      ]);
    }).toList();

    return Container(
      decoration: BoxDecoration(color: AppColors.card,
          borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.electric_bolt_outlined, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(context.l10n.historyMotorActivityByHourHeader,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary, letterSpacing: ls(1.0))),
        ]),
        const SizedBox(height: 4),
        Text(context.l10n.historyReadingsWithMotorRunning,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        SizedBox(
          height: 100,
          child: BarChart(BarChartData(
            minY: 0, maxY: 100,
            barGroups: barGroups,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(sideTitles: SideTitles(
                showTitles: true, reservedSize: 16,
                getTitlesWidget: (v, _) {
                  final h = v.toInt();
                  if (h % 6 != 0) return const SizedBox.shrink();
                  return Text(l10nNow.durH(h.toString().padLeft(2,"0")),
                      style: TextStyle(fontSize: 8,
                          color: AppColors.textSecondary));
                },
              )),
              leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFF1E3A5F),
                getTooltipItem: (g, _, r, _) =>
                    BarTooltipItem('${g.x}:00\n${r.toY.toInt()}%',
                        const TextStyle(color: Colors.white,
                            fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),
          )),
        ),
      ]),
    );
  }
}

// ── Recent readings table ─────────────────────────────────────────────────────
class _ReadingsTable extends StatelessWidget {
  const _ReadingsTable({required this.entries});
  final List<HistoryEntryModel> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.card,
          borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(children: [
            Icon(Icons.format_list_bulleted, size: 14,
                color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(context.l10n.historyRecentReadingsHeader,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary, letterSpacing: ls(1.0))),
            const Spacer(),
            Text(context.l10n.historyRecordsCount(entries.length),
                style: TextStyle(fontSize: 11,
                    color: AppColors.textSecondary)),
          ]),
        ),
        Divider(height: 1, color: AppColors.border),

        // Header row
        Container(
          color: AppColors.cardSubtle,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Expanded(flex: 3, child: Text(context.l10n.historyTime,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary))),
            Expanded(flex: 2, child: Text(context.l10n.historyLevel,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary))),
            Expanded(flex: 2, child: Text(context.l10n.historyMotor,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary))),
            Expanded(flex: 2, child: Text(context.l10n.historyCt,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary))),
          ]),
        ),
        Divider(height: 1, color: AppColors.border),

        ...entries.take(30).map((e) => _ReadingRow(entry: e)),

        if (entries.length > 30) ...[
          Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(context.l10n.historyMoreReadings(entries.length - 30),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11,
                    color: AppColors.textSecondary)),
          ),
        ],
      ]),
    );
  }
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow({required this.entry});
  final HistoryEntryModel entry;

  @override
  Widget build(BuildContext context) {
    final levelColor = entry.isValid
        ? AppColors.forLevel(entry.waterLevelPercent)
        : AppColors.textDisabled;
    final motorColor = _motorColor(entry.motorState);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.cardSubtle))),
      child: Row(children: [
        Expanded(flex: 3, child: Text(_fmtTime(entry.timestamp),
            style: TextStyle(fontSize: 11,
                color: AppColors.textSecondary))),
        Expanded(flex: 2, child: Text(
            entry.isValid ? '${entry.waterLevelPercent}%' : context.l10n.unknown,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                color: levelColor))),
        Expanded(flex: 2, child: Row(children: [
          Container(width: 7, height: 7,
              decoration: BoxDecoration(color: motorColor,
                  shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(_motorShort(entry.motorState),
              style: TextStyle(fontSize: 11, color: motorColor,
                  fontWeight: FontWeight.w600)),
        ])),
        Expanded(flex: 2, child: Text(
            entry.motorCurrentAmps != null
                ? entry.motorCurrentAmps!.toStringAsFixed(1)
                : context.l10n.unknown,
            style: TextStyle(fontSize: 11,
                color: AppColors.textSecondary))),
      ]),
    );
  }

  Color _motorColor(String s) => switch (s) {
    AppConstants.motorRunning   => AppColors.success,
    AppConstants.motorRequested => AppColors.warning,
    AppConstants.motorFault     => AppColors.critical,
    AppConstants.motorCooldown  => AppColors.info,
    _                           => AppColors.textDisabled,
  };

  String _motorShort(String s) => switch (s) {
    AppConstants.motorRunning   => l10nNow.historyRun,
    AppConstants.motorRequested => l10nNow.historyStart,
    AppConstants.motorStopping  => l10nNow.historyStop,
    AppConstants.motorCooldown  => l10nNow.historyCool,
    AppConstants.motorFault     => l10nNow.historyFault,
    _                           => l10nNow.historyIdle,
  };

  String _fmtTime(DateTime dt) {
    final now = DateTime.now();
    if (now.difference(dt).inHours < 24) {
      return '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    }
    return '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value,
      required this.color});
  final String label;
  final String value;
  final Color  color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: AppColors.card,
        borderRadius: BorderRadius.circular(12), boxShadow: _kShadow),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 10,
          fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
      const SizedBox(height: 2),
      Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900,
          color: color, letterSpacing: ls(-0.5))),
    ]),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.range});
  final HistoryRange range;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(32),
    decoration: BoxDecoration(color: AppColors.card,
        borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
    child: Column(children: [
      Container(padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              shape: BoxShape.circle),
          child: Icon(Icons.show_chart_rounded, size: 36,
              color: AppColors.primary)),
      const SizedBox(height: 14),
      Text(context.l10n.historyNoHistoryYet, style: TextStyle(fontSize: 16,
          fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      Text(context.l10n.historyReadingsLastWillAppear(range.label),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
    ]),
  );
}

// ── Motor runs log ────────────────────────────────────────────────────────────
class _MotorRunsCard extends ConsumerWidget {
  const _MotorRunsCard({required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(motorLogsProvider(deviceId));
    return Container(
      decoration: BoxDecoration(color: AppColors.card,
          borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.history_outlined, size: 14,
              color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(context.l10n.historyMotorRunsHeader, style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, color: AppColors.textSecondary,
              letterSpacing: ls(1.0))),
        ]),
        const SizedBox(height: 10),
        logsAsync.when(
          loading: () => SizedBox(height: 60,
              child: Center(child: CircularProgressIndicator(
                  color: AppColors.primary, strokeWidth: 2))),
          error: (e, _) => Text(context.l10n.historyFailedToLoad('$e'),
              style: const TextStyle(color: AppColors.critical, fontSize: 12)),
          data: (logs) => logs.isEmpty
              ? Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: Text(context.l10n.historyNoMotorRunRecords,
                      style: TextStyle(fontSize: 13,
                          color: AppColors.textSecondary))))
              : Column(children: logs.map((log) => _MotorRunRow(log: log)).toList()),
        ),
      ]),
    );
  }
}

class _MotorRunRow extends StatelessWidget {
  const _MotorRunRow({required this.log});
  final MotorLogModel log;

  @override
  Widget build(BuildContext context) {
    final timeStr = '${log.timeApprox ? '\u2248 ' : ''}${_fmt(log.startedAt)}';
    final trigger = switch (log.startedBy) {
      'auto'   => context.l10n.modeAuto,
      'button' => context.l10n.historyButton,
      _        => context.l10n.modeManual,
    };
    final triggerColor = switch (log.startedBy) {
      'auto'   => AppColors.primary,
      'button' => AppColors.secondary,
      _        => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(children: [
        Container(
          width: 6, height: 6,
          decoration: const BoxDecoration(
              color: AppColors.motorRunning, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(timeStr, style: TextStyle(fontSize: 13,
              fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          const SizedBox(height: 2),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: triggerColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4)),
              child: Text(trigger, style: TextStyle(fontSize: 10,
                  fontWeight: FontWeight.w700, color: triggerColor)),
            ),
            const SizedBox(width: 6),
            if (log.startLevel > 0 || log.endLevel > 0)
              Text('${log.startLevel}% → ${log.endLevel}%',
                  style: TextStyle(fontSize: 11,
                      color: AppColors.textSecondary)),
          ]),
          if (log.waterArrivalSeconds != null || log.fillSeconds != null)
            Text([
              if (log.waterArrivalSeconds != null)
                context.l10n.historyWaterIn(
                    fmtDuration(Duration(seconds: log.waterArrivalSeconds!))),
              if (log.fillSeconds != null)
                context.l10n.historyFillFor(
                    fmtDuration(Duration(seconds: log.fillSeconds!))),
            ].join(' \u00b7 '),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5,
                    color: AppColors.textSecondary)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(fmtDuration(log.duration), style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: AppColors.textPrimary)),
          if (log.runAvgAmps != null)
            Text(context.l10n.historyRunAmps(log.runAvgAmps!.toStringAsFixed(1),
                log.runPeakAmps != null ? context.l10n.historyRunPeak(log.runPeakAmps!.toStringAsFixed(1)) : ''),
                style: TextStyle(fontSize: 10.5,
                    color: AppColors.textSecondary)),
        ]),
      ]),
    );
  }

  String _fmt(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) {
      return l10nNow.historyTodayAt('${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}');
    } else if (diff.inDays == 1) {
      return l10nNow.historyYesterdayAt('${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}');
    }
    return '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: AppColors.card,
        borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: AppColors.critical),
      const SizedBox(width: 12),
      Expanded(child: Text(message,
          style: const TextStyle(color: AppColors.critical))),
    ]),
  );
}
