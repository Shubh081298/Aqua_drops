import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/l10n/app_localizations.dart';
import 'package:water_level_monitor/l10n/hub_text.dart';

/// Sentences exactly as hub firmware 2.6.x writes them (control.ino,
/// motor_health.ino, ug_tank.ino), with the numbers each must keep.
const _samples = <String, List<String>>{
  'Motor started automatically at 30%': ['30'],
  'Motor running but the hub relay is OFF (4.2 A): contactor stuck or started at the starter. Switch it off at the starter.': ['4.2'],
  'Tank full (100%) — motor stopped': ['100'],
  'Water level 0% (alert at 15%)': ['0', '15'],
  'No signal from tank node for 15 min': ['15'],
  'Tank level stale near full — motor stopped': [],
  'Tank level unknown for 2 min — motor stopped': ['2'],
  'Motor started 7 times in the last hour — check floats, leaks or the min/max levels': ['7'],
  'Phase currents unbalanced 12% — check the supply voltage or the motor winding': ['12'],
  'Running current rising (125% of normal), check pump or bearings': ['125'],
  'UG tank empty — motor stopped': [],
  'UG tank empty — motor blocked': [],
  'phase missing at start (L2)': ['2'],
  'no current after start': [],
  'max runtime 60 min reached': ['60'],
  'overload 12.3 A > 10.0 A': ['12.3', '10.0'],
  'current lost while running': [],
  'phase loss on L3': ['3'],
  'phase imbalance 25%': ['25'],
  'dry run: 1.1 A < 60% of 3.0 A': ['1.1', '3.0'],
  'No water at inlet for 90 s — dry run or motor not working': ['90'],
  'Tank level not rising for 20 min — check floats, valve, pipe or pump': ['20'],
};

void main() {
  for (final code in ['mr', 'hi']) {
    final l = lookupAppLocalizations(Locale(code));
    group('hub text in $code', () {
      _samples.forEach((raw, nums) {
        test(raw, () {
          final out = localizeHubText(l, raw);
          expect(out, isNot(raw), reason: 'not translated');
          expect(RegExp(r'[a-z]{4,}').hasMatch(out.replaceAll(RegExp(r'\b(dBm|AquaDrops)\b'), '')),
              isFalse, reason: 'English left: $out');
          for (final n in nums) {
            expect(out, contains(n), reason: 'number $n lost: $out');
          }
        });
      });
    });
  }

  test('English keeps the meaning and the numbers', () {
    final l = lookupAppLocalizations(const Locale('en'));
    expect(localizeHubText(l, 'Water level 0% (alert at 15%)'), 'Water level 0% (alert at 15%)');
    expect(localizeHubText(l, 'overload 12.3 A > 10.0 A'), 'Overload: 12.3 A, limit 10.0 A');
  });

  test('unknown text is returned unchanged', () {
    final l = lookupAppLocalizations(const Locale('mr'));
    const raw = 'Some message from a newer hub';
    expect(localizeHubText(l, raw), raw);
  });
}
