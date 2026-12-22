import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'app_localizations.dart';
import 'locale_controller.dart';

export 'app_localizations.dart';

/// Short handle: `context.l10n.someKey`.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// For code with no BuildContext (top-level helpers, models, painters):
/// the strings of the language picked right now.
AppLocalizations get l10nNow =>
    lookupAppLocalizations(LocaleController.instance.locale);

/// DateFormat in the app language, always with digits 0-9 (Marathi would
/// otherwise use Devanagari digits).
DateFormat appDateFormat(DateFormat Function(String locale) make) {
  try {
    return make(LocaleController.instance.code)..useNativeDigits = false;
  } catch (_) {
    return make('en');
  }
}

/// Clock time, e.g. "4:05 PM" in the app language.
String fmtClock(DateTime t) => appDateFormat((l) => DateFormat.jm(l)).format(t);
