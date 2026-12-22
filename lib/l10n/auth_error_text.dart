import 'package:flutter/widgets.dart';
import 'app_localizations.dart';

/// AuthRepository returns fixed English messages (the repository is logic and
/// stays English). This shows them in the active language: the raw text is
/// matched against the English ARB values; anything unknown is returned as is.
String localizeAuthError(AppLocalizations l, String raw) {
  final en = lookupAppLocalizations(const Locale('en'));
  final pairs = <String, String>{
    en.authCouldNotCreateAccount: l.authCouldNotCreateAccount,
    en.authAccountWithEmailAlready: l.authAccountWithEmailAlready,
    en.authPasswordTooWeakUse: l.authPasswordTooWeakUse,
    en.authPleaseEnterValidEmail: l.authPleaseEnterValidEmail,
    en.authSignUpNotEnabled: l.authSignUpNotEnabled,
    en.authNoInternetConnectionPlease: l.authNoInternetConnectionPlease,
    en.authSignUpFailedPlease: l.authSignUpFailedPlease,
    en.authNoAccountFoundWith: l.authNoAccountFoundWith,
    en.authIncorrectPassword: l.authIncorrectPassword,
    en.authAccountHasBeenDisabled: l.authAccountHasBeenDisabled,
    en.authTooManyAttemptsPlease: l.authTooManyAttemptsPlease,
    en.authInvalidEmailPassword: l.authInvalidEmailPassword,
    en.authSignFailedPleaseTry: l.authSignFailedPleaseTry,
  };
  return pairs[raw.trim()] ?? raw;
}
