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

/// Short duration in the app language, e.g. "1h 5m", "3m 20s", "45s".
/// With [seconds] false, anything under an hour is shown in whole minutes.
String fmtDuration(Duration d, {bool seconds = true}) {
  final l = l10nNow;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  if (h > 0) return m == 0 ? l.durH('$h') : l.durHM('$h', '$m');
  if (!seconds) return l.durM('${d.inMinutes}');
  if (m == 0) return l.durS('$s');
  return s == 0 ? l.durM('$m') : l.durMS('$m', '$s');
}
