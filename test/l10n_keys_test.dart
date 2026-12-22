import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/l10n/app_localizations.dart';
import 'package:water_level_monitor/l10n/locale_controller.dart';

Map<String, dynamic> _arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

Set<String> _placeholders(String msg) =>
    RegExp(r'\{(\w+)[,}]').allMatches(msg).map((m) => m.group(1)!).toSet();

void main() {
  final en = _arb('en');

  for (final code in ['mr', 'hi']) {
    group('app_$code.arb', () {
      final arb = _arb(code);

      test('has no keys that English does not have', () {
        expect(_keys(arb).difference(_keys(en)), isEmpty);
      });

      test('uses the same placeholders as English', () {
        for (final k in _keys(arb)) {
          expect(_placeholders(arb[k] as String),
              _placeholders(en[k] as String),
              reason: '$code/$k');
        }
      });

      test('uses digits 0-9 only (no Devanagari digits)', () {
        for (final k in _keys(arb)) {
          expect(RegExp('[\u0966-\u096F]').hasMatch(arb[k] as String), isFalse,
              reason: '$code/$k');
        }
      });

      // Fails until Claude Chat's translations are in: lists what is missing.
      test('has every English key', () {
        final missing = _keys(en).difference(_keys(arb)).toList()..sort();
        expect(missing, isEmpty,
            reason: '${missing.length} keys missing in app_$code.arb');
      }, skip: 'Waiting for the mr/hi translations from Claude Chat '
          '(Phase 1 ships only the 18 old login strings).');
    });
  }

  test('language codes: only en / mr / hi, anything else falls back to en', () {
    expect(normalizeLanguage('mr'), 'mr');
    expect(normalizeLanguage('hi'), 'hi');
    expect(normalizeLanguage('EN'), 'en');
    expect(normalizeLanguage(null), 'en');
    expect(normalizeLanguage('मराठी'), 'en');
    expect(AppLocalizations.supportedLocales.map((l) => l.languageCode),
        unorderedEquals(['en', 'mr', 'hi']));
  });

  test('every language builds its strings', () {
    for (final c in LocaleController.supported) {
      final l = lookupAppLocalizations(Locale(c));
      expect(l.signIn, isNotEmpty);
      expect(l.hubListDevicesAssigned(2), isNotEmpty);
    }
  });
}
