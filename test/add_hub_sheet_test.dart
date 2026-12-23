import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/features/user/screens/search_hub_sheet.dart';
import 'package:water_level_monitor/l10n/app_localizations.dart';

/// The Add Hub sheet must not overflow when the "set up a new hub" help is
/// open (it did by 12 px in Hindi), and the message below must stay reachable.
void main() {
  for (final code in ['en', 'mr', 'hi']) {
    testWidgets('Add Hub sheet with help open does not overflow ($code)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2392);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      // Collect layout overflows only; other debug notices are not this test's job.
      final overflows = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) overflows.add(d.exceptionAsString());
      };

      final l = lookupAppLocalizations(Locale(code));
      await tester.pumpWidget(MaterialApp(
        locale: Locale(code),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Align(
            alignment: Alignment.bottomCenter, child: SearchHubSheet())),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.addHubSetUpNewHub));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      final message = find.text(l.addHubEnterDeviceCodeAbove).hitTestable();
      final reachable = message.evaluate().isNotEmpty;

      // A code that is too short shows the error view in the same space.
      await tester.tap(find.text(l.addHubFind));
      await tester.pumpAndSettle();
      final errorShown = find.text(l.addHubCodeLengthError).evaluate().isNotEmpty;

      FlutterError.onError = old;
      expect(overflows, isEmpty);
      expect(reachable, isTrue);
      expect(errorShown, isTrue);
    });
  }
}
