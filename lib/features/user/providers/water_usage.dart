import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_constants.dart';
import '../../../models/history_entry_model.dart';

// ─── Water filled / used, estimated from the tank level history ───────────────
//
// Logic-based estimate, not a flow meter:
//   * the level sensor only moves in steps (the float switches), so
//   * every RISE between two readings counts as water filled, and
//   * every FALL counts as water used.
// Litres = percent step x tank capacity / 100. Accurate to about one step.
// Water used while the motor is filling the tank is hidden inside the net rise,
// so "used" can be slightly low on heavy-pumping days.

class WaterUsage {
  const WaterUsage({
    required this.filledPct,
    required this.usedPct,
    this.minLevel,
    this.maxLevel,
  });
  final int  filledPct;   // sum of all level rises, in tank-percent
  final int  usedPct;     // sum of all level falls, in tank-percent
  final int? minLevel;    // lowest valid level in the window
  final int? maxLevel;    // highest valid level in the window
  bool get hasData => minLevel != null;

  static int litres(int pct, int capacityLitres) =>
      (capacityLitres * pct / 100).round();
}

class DayUsage {
  const DayUsage({
    required this.day,
    required this.filledPct,
    required this.usedPct,
    required this.hasData,
  });
  final DateTime day;      // local date, midnight
  final int  filledPct;
  final int  usedPct;
  final bool hasData;      // at least one valid reading that day
}

/// Valid readings only, oldest first, with one-reading flicker removed
/// (a reading that differs from two equal neighbours, e.g. 75, 50, 75 from a
/// splashing float). Real moves are kept, so totals are not changed by this.
List<HistoryEntryModel> cleanLevels(List<HistoryEntryModel> rows) {
  final v = rows.where((e) => e.isValid).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  if (v.length < 3) return v;
  final out = <HistoryEntryModel>[v.first];
  for (var i = 1; i < v.length - 1; i++) {
    final p = v[i - 1].waterLevelPercent;
    final n = v[i + 1].waterLevelPercent;
    final c = v[i].waterLevelPercent;
    if (p == n && c != p) continue;          // flicker
    out.add(v[i]);
  }
  out.add(v.last);
  return out;
}

WaterUsage computeWaterUsage(List<HistoryEntryModel> rows) {
  final v = cleanLevels(rows);
  if (v.isEmpty) return const WaterUsage(filledPct: 0, usedPct: 0);
  var filled = 0, used = 0;
  var lo = v.first.waterLevelPercent, hi = lo;
  for (var i = 1; i < v.length; i++) {
    final d = v[i].waterLevelPercent - v[i - 1].waterLevelPercent;
    if (d > 0) { filled += d; } else if (d < 0) { used -= d; }
    final l = v[i].waterLevelPercent;
    if (l < lo) lo = l;
    if (l > hi) hi = l;
  }
  return WaterUsage(filledPct: filled, usedPct: used, minLevel: lo, maxLevel: hi);
}

/// One entry per local calendar day, oldest first, ending with today.
/// A change is counted on the day of the later reading.
List<DayUsage> computeDailyUsage(List<HistoryEntryModel> rows,
    {int days = 7, DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final dayList = [
    for (var i = days - 1; i >= 0; i--)
      DateTime(today.year, today.month, today.day - i),
  ];
  final filled = <DateTime, int>{for (final d in dayList) d: 0};
  final used   = <DateTime, int>{for (final d in dayList) d: 0};
  final seen   = <DateTime>{};

  final v = cleanLevels(rows);
  for (var i = 0; i < v.length; i++) {
    final t = v[i].timestamp.toLocal();
    final k = DateTime(t.year, t.month, t.day);
    if (!filled.containsKey(k)) continue;
    seen.add(k);
    if (i == 0) continue;
    final d = v[i].waterLevelPercent - v[i - 1].waterLevelPercent;
    if (d > 0) { filled[k] = filled[k]! + d; }
    else if (d < 0) { used[k] = used[k]! - d; }
  }
  return [
    for (final d in dayList)
      DayUsage(day: d, filledPct: filled[d]!, usedPct: used[d]!,
          hasData: seen.contains(d)),
  ];
}

/// Readings from the start of the day 6 days ago until now (about 150 per
/// day: the hub writes one every 10 minutes and on each motor change).
final waterWeekHistoryProvider =
    FutureProvider.family<List<HistoryEntryModel>, String>((ref, deviceId) async {
  final now   = DateTime.now();
  final start = DateTime(now.year, now.month, now.day - 6);
  final snap = await FirebaseFirestore.instance
      .collection(AppConstants.colDevices)
      .doc(deviceId)
      .collection(AppConstants.colHistory)
      .where('timestamp', isGreaterThan: Timestamp.fromDate(start))
      .orderBy('timestamp', descending: false)
      .limit(1500)
      .get();
  return snap.docs
      .map((d) => HistoryEntryModel.fromFirestore(
          d as DocumentSnapshot<Map<String, dynamic>>))
      .toList();
});
