import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/features/user/providers/water_usage.dart';
import 'package:water_level_monitor/models/history_entry_model.dart';

HistoryEntryModel e(DateTime t, int lvl, {String v = 'valid'}) =>
    HistoryEntryModel(id: '', timestamp: t, waterLevelPercent: lvl,
        levelValidity: v, motorState: 'idle');

void main() {
  final t0 = DateTime(2026, 12, 22, 6);
  DateTime m(int mins) => t0.add(Duration(minutes: mins));

  test('rises are filled, falls are used', () {
    final u = computeWaterUsage([
      e(m(0), 50), e(m(10), 25), e(m(20), 25), e(m(30), 75), e(m(40), 75),
      e(m(50), 100), e(m(60), 100), e(m(70), 50), e(m(80), 50),
    ]);
    expect(u.usedPct, 25 + 50);     // 50->25, 100->50
    expect(u.filledPct, 50 + 25);   // 25->75, 75->100
    expect(u.minLevel, 25);
    expect(u.maxLevel, 100);
    expect(WaterUsage.litres(u.usedPct, 1000), 750);
  });

  test('one-reading flicker is ignored', () {
    final u = computeWaterUsage([
      e(m(0), 75), e(m(10), 75), e(m(20), 50), e(m(30), 75), e(m(40), 75),
    ]);
    expect(u.usedPct, 0);
    expect(u.filledPct, 0);
  });

  test('invalid readings are skipped', () {
    final u = computeWaterUsage([
      e(m(0), 100), e(m(10), 0, v: 'fault'), e(m(20), 75), e(m(30), 75),
    ]);
    expect(u.usedPct, 25);
    expect(u.filledPct, 0);
  });

  test('no data', () {
    expect(computeWaterUsage([]).hasData, false);
    expect(computeWaterUsage([e(m(0), 50, v: 'fault')]).hasData, false);
  });

  test('daily buckets use the day of the later reading', () {
    final now = DateTime(2026, 12, 22, 12);
    final days = computeDailyUsage([
      e(DateTime(2026, 12, 21, 23, 50), 100), e(DateTime(2026, 12, 21, 23, 55), 100),
      e(DateTime(2026, 12, 22, 0, 5), 75),    // drop counted on the 22nd
      e(DateTime(2026, 12, 22, 0, 15), 75),
      e(DateTime(2026, 12, 22, 9, 0), 100), e(DateTime(2026, 12, 22, 9, 10), 100),
    ], now: now);
    expect(days.length, 7);
    expect(days.last.day, DateTime(2026, 12, 22));
    expect(days.last.usedPct, 25);
    expect(days.last.filledPct, 25);
    expect(days[5].usedPct, 0);
    expect(days[5].hasData, true);
    expect(days[0].hasData, false);
  });
}
