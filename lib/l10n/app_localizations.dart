import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_mr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account'**
  String get signInTitle;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get emailRequired;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get emailInvalid;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Minimum 6 characters'**
  String get passwordMinLength;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Enter your registered email and we\'ll send a reset link.'**
  String get resetHint;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Send Link'**
  String get sendLink;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Your role is detected automatically'**
  String get roleAuto;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admin;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get owner;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Reset email sent · check your inbox.'**
  String get resetSent;

  /// Login screen (from the old AppStrings)
  ///
  /// In en, this message translates to:
  /// **'Failed to send reset email.'**
  String get resetFailed;

  /// Sign in / sign up error message: error message
  ///
  /// In en, this message translates to:
  /// **'Could not create your account. Please try again.'**
  String get authCouldNotCreateAccount;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists. Please sign in.'**
  String get authAccountWithEmailAlready;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Password is too weak. Use at least 6 characters.'**
  String get authPasswordTooWeakUse;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get authPleaseEnterValidEmail;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Sign-up is not enabled. Please contact support.'**
  String get authSignUpNotEnabled;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Please try again.'**
  String get authNoInternetConnectionPlease;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Sign up failed. Please try again.'**
  String get authSignUpFailedPlease;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'No account found with this email.'**
  String get authNoAccountFoundWith;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get authIncorrectPassword;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get authAccountHasBeenDisabled;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get authTooManyAttemptsPlease;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password.'**
  String get authInvalidEmailPassword;

  /// Sign in / sign up error message: text
  ///
  /// In en, this message translates to:
  /// **'Sign in failed. Please try again.'**
  String get authSignFailedPleaseTry;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Account suspended'**
  String get accountStatusAccountSuspended;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Your account has been disabled by the administrator. Please contact Aqua Drops support to reactivate it.'**
  String get accountStatusAccountHasBeenDisabled;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Registration declined'**
  String get accountStatusRegistrationDeclined;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Your registration was not approved. Please contact Aqua Drops support for help.'**
  String get accountStatusRegistrationWasNotApproved;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get accountStatusWaitingApproval;

  /// Account status screen (pending / suspended / declined): text
  ///
  /// In en, this message translates to:
  /// **'Thanks for registering! Your account is being reviewed. You will get access automatically as soon as it is approved - you can keep this screen open.'**
  String get accountStatusPendingBody;

  /// Button / tooltip
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Signed in, but no profile was found for this account. Please contact your administrator.'**
  String get loginSignedButNoProfile;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your network and try again.'**
  String get loginNoInternetConnectionCheck;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account details. Please contact your administrator.'**
  String get loginWeCouldnTLoad;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get loginSomethingWentWrongPlease;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcomeBack;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Sign in to your Aqua Drops account'**
  String get loginSignAquaDropsAccount;

  /// Login screen: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get loginEnterPassword;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get loginShowPassword;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get loginHidePassword;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get loginDonTHaveAccount;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get loginCreateAccount;

  /// Login screen: text
  ///
  /// In en, this message translates to:
  /// **'© 2026 Aqua Drops'**
  String get loginCopyright;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get registerCreateAccount;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Start monitoring your water levels today.'**
  String get registerStartMonitoringWaterLevels;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get registerFullName;

  /// Registration screen: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'Shubham Kumar'**
  String get registerFullNameHint;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Full name is required'**
  String get registerFullNameRequired;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get registerEmailAddress;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get registerEmailRequired;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get registerEnterValidEmailAddress;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get registerPhoneNumber;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Phone number is required'**
  String get registerPhoneNumberRequired;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get registerPassword;

  /// Registration screen: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'Min. 8 characters'**
  String get registerMin8Characters;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get registerPasswordRequired;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get registerPasswordMustAtLeast;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get registerConfirmPassword;

  /// Registration screen: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password'**
  String get registerReEnterPassword;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password'**
  String get registerPleaseConfirmPassword;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get registerPasswordsDoNotMatch;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get registerCreateAccountButton;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get registerAlreadyHaveAccount;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get registerSignInLink;

  /// Registration screen: text
  ///
  /// In en, this message translates to:
  /// **'New accounts require administrator approval before access is granted.'**
  String get registerNewAccountsRequireAdministrator;

  /// Splash screen: text
  ///
  /// In en, this message translates to:
  /// **'Powered by '**
  String get splashPoweredBy;

  /// Sign-out confirm dialog: title
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutDialogSignOut;

  /// Sign-out confirm dialog: dialog / snackbar text
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to use the app.'**
  String get signOutDialogYouWillNeedSign;

  /// Dialog button
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// Dialog button
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// Alerts: error message: error message
  ///
  /// In en, this message translates to:
  /// **'Alert not found'**
  String get alertsErrorAlertNotFound;

  /// Alerts: error message: error message
  ///
  /// In en, this message translates to:
  /// **'Only resolved alerts can be cleared'**
  String get alertsErrorOnlyResolvedAlertsCan;

  /// Settings save / motor summary: error message
  ///
  /// In en, this message translates to:
  /// **'Motor ON level must be below the motor OFF level'**
  String get deviceMotorLevelMustBelow;

  /// Settings save / motor summary: error message. {overloadMinAmps}, {overloadMaxAmps} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Motor overload must be between {overloadMinAmps} and {overloadMaxAmps} A'**
  String deviceMotorOverloadMustBetween(
    String overloadMinAmps,
    String overloadMaxAmps,
  );

  /// Settings save / motor summary: error message
  ///
  /// In en, this message translates to:
  /// **'Tank level percentages must rise from 1 to 100'**
  String get deviceTankLevelPercentagesMust;

  /// Settings save / motor summary: text
  ///
  /// In en, this message translates to:
  /// **'No activity'**
  String get deviceNoActivity;

  /// Bottom navigation tab / page title
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navAlerts;

  /// Alerts screen: text. {activeCount} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'{activeCount} active'**
  String alertsActive(String activeCount);

  /// Alerts screen: text. {needs} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'NEEDS ATTENTION · {needs}'**
  String alertsNeedsAttentionHeader(int needs);

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'NEEDS ATTENTION · 0'**
  String get alertsNeedsAttention0Header;

  /// Alerts screen: text. {earlier} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'EARLIER · {earlier}'**
  String alertsEarlierHeader(int earlier);

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get alertsClearAll;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get alertsShowFewer;

  /// Alerts screen: text. {earlier} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Show all {earlier}'**
  String alertsShowAll(int earlier);

  /// Snackbar after a failed action; {error} is the technical reason (stays English)
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorWithDetails(String error);

  /// Alerts screen: title
  ///
  /// In en, this message translates to:
  /// **'Clear resolved alerts?'**
  String get alertsClearResolvedAlerts;

  /// Alerts: Clear all confirm dialog text
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 resolved alert will be removed from this list.} other{{count} resolved alerts will be removed from this list.}} Your alert history is kept.'**
  String alertsClearConfirmBody(int count);

  /// Button: hide a resolved alert
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// Alerts: snackbar after Clear all
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 alert} other{Cleared {count} alerts}}'**
  String alertsClearedCount(int count);

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get alertsAll;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get alertsFilterActive;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get alertsResolved;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Nothing needs attention. Your system is running normally.'**
  String get alertsNothingNeedsAttentionSystem;

  /// Alerts screen: text. {level} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Level: {level}%'**
  String alertsLevel(String level);

  /// Alerts screen: text. {acknowledgedAt} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Acknowledged {acknowledgedAt}'**
  String alertsAcknowledged(String acknowledgedAt);

  /// Alerts screen: label
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get alertsAcknowledge;

  /// Alerts screen: label
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get alertsResolve;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Resolving stops the hub beeping. If the problem is still there, you’ll get a new alert in 30 minutes.'**
  String get alertsResolvingStopsHubBeeping;

  /// Alerts screen: text. {resolvedAt} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Resolved {resolvedAt}'**
  String alertsResolvedAt(String resolvedAt);

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'The hub has switched its relay off, but the motor is still drawing current. Switch the motor off at the starter / main switch now.'**
  String get alertsHubHasSwitchedIts;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Critical Low Water'**
  String get alertsCriticalLowWater;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Auto-Started'**
  String get alertsMotorAutoStarted;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Tank Full'**
  String get alertsTankFull;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Dry Run Detected'**
  String get alertsDryRunDetected;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Hub Offline'**
  String get alertsHubOffline;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Overload'**
  String get alertsMotorOverload;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Switch off at the starter'**
  String get alertsSwitchOffAtStarter;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Fault'**
  String get alertsMotorFault;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Underground Tank Empty'**
  String get alertsUndergroundTankEmpty;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Phase Lost - Motor Stopped'**
  String get alertsPhaseLostMotorStopped;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Current Imbalance'**
  String get alertsCurrentImbalance;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Running Current Rising'**
  String get alertsRunningCurrentRising;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Starting Too Often'**
  String get alertsMotorStartingTooOften;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Alert'**
  String get alertsAlert;

  /// Time ago, under 1 minute
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// Time ago in minutes, short form (5m ago)
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String minutesAgo(int minutes);

  /// Time ago in hours, short form
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hoursAgo(int hours);

  /// Time ago in days, short form
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String daysAgo(int days);

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'● Active'**
  String get alertsBadgeActive;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'✓ Acknowledged'**
  String get alertsBadgeAcknowledged;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'✓ Resolved'**
  String get alertsBadgeResolved;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'No active alerts'**
  String get alertsNoActiveAlerts;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'No alerts yet'**
  String get alertsNoAlertsYet;

  /// Alerts screen: text
  ///
  /// In en, this message translates to:
  /// **'Your system is running normally.'**
  String get alertsSystemRunningNormally;

  /// Bottom navigation tab / page title
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get navHistory;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Min Level'**
  String get historyMinLevel;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Avg Level'**
  String get historyAvgLevel;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Max Level'**
  String get historyMaxLevel;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Readings'**
  String get historyReadings;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Motor Runs'**
  String get historyMotorRuns;

  /// History screen: label
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get historyPeriod;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'WATER USED PER DAY'**
  String get historyWaterUsedPerDayHeader;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get historyLast7Days;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get historyLoading;

  /// Empty chart / card
  ///
  /// In en, this message translates to:
  /// **'No readings yet'**
  String get noReadingsYet;

  /// History screen: text. {unit} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **' {unit} average per day'**
  String historyAveragePerDay(String unit);

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyToday;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Logic-based consumption estimate from the tank level sensors. Accurate to about one level step; today is partial until midnight.'**
  String get historyLogicBasedConsumptionEstimate;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'WATER LEVEL TREND'**
  String get historyWaterLevelTrendHeader;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR ACTIVITY BY HOUR'**
  String get historyMotorActivityByHourHeader;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'% of readings with motor running'**
  String get historyReadingsWithMotorRunning;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'RECENT READINGS'**
  String get historyRecentReadingsHeader;

  /// History > Recent readings: count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}}'**
  String historyRecordsCount(int count);

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get historyTime;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get historyLevel;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor'**
  String get historyMotor;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'CT (A)'**
  String get historyCt;

  /// History > Recent readings: rows not shown
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more reading} other{+{count} more readings}}'**
  String historyMoreReadings(int count);

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get historyRun;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get historyStart;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get historyStop;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Cool'**
  String get historyCool;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Fault'**
  String get historyFault;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get historyIdle;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'No history yet'**
  String get historyNoHistoryYet;

  /// History screen: text. {label} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Readings for the last {label} will appear here once your hub starts logging.'**
  String historyReadingsLastWillAppear(String label);

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR RUNS'**
  String get historyMotorRunsHeader;

  /// History screen: text. {e} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String historyFailedToLoad(String error);

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'No motor run records yet'**
  String get historyNoMotorRunRecords;

  /// Operating mode name
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get modeAuto;

  /// History screen: text
  ///
  /// In en, this message translates to:
  /// **'Button'**
  String get historyButton;

  /// Operating mode name
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get modeManual;

  /// History > Motor runs row: average current; {peak} is empty or the peak text
  ///
  /// In en, this message translates to:
  /// **'avg {avg} A{peak}'**
  String historyRunAmps(String avg, String peak);

  /// History > Motor runs row: peak current (starts with a space and a dot)
  ///
  /// In en, this message translates to:
  /// **' · peak {peak} A'**
  String historyRunPeak(String peak);

  /// History: time label for today
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String historyTodayAt(String time);

  /// History: time label for yesterday
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String historyYesterdayAt(String time);

  /// Button to add a new hub
  ///
  /// In en, this message translates to:
  /// **'Add Hub'**
  String get addHubButton;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get hubListOwner;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'No devices yet'**
  String get hubListNoDevicesYet;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'If your hub is already powered on and connected to Wi-Fi, tap Search to find and claim it.'**
  String get hubListIfHubAlreadyPowered;

  /// My Devices list (owner home): label
  ///
  /// In en, this message translates to:
  /// **'Search for Hub'**
  String get hubListSearchHub;

  /// My Devices list (owner home): title
  ///
  /// In en, this message translates to:
  /// **'My Devices'**
  String get hubListMyDevices;

  /// My Devices list (owner home): title
  ///
  /// In en, this message translates to:
  /// **'Your tanks and hubs at a glance'**
  String get hubListTanksHubsAtGlance;

  /// My Devices list: count line
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 device assigned} other{{count} devices assigned}}'**
  String hubListDevicesAssigned(int count);

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Tap a device to monitor and control it'**
  String get hubListTapDeviceMonitorControl;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Open dashboard'**
  String get hubListOpenDashboard;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get hubListIdle;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get hubListStarting;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get hubListRunning;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Stopping'**
  String get hubListStopping;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Cooldown'**
  String get hubListCooldown;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Fault ⚠'**
  String get hubListFault;

  /// Status word when nothing is known yet
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// Hub / node status word
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// Hub / node status word
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// My Devices list (owner home): text
  ///
  /// In en, this message translates to:
  /// **'Waiting for first reading'**
  String get hubListWaitingFirstReading;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'The device code has 6 characters.'**
  String get addHubCodeLengthError;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): error message. {code} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'No hub found with code {code}. Check the code and make sure the hub is connected to Wi-Fi.'**
  String addHubNoHubFoundWith(String code);

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): error message
  ///
  /// In en, this message translates to:
  /// **'This hub has not finished registering. Wait a minute and try again.'**
  String get addHubHubHasNotFinished;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): error message
  ///
  /// In en, this message translates to:
  /// **'This hub is already added to an account.'**
  String get addHubHubAlreadyAddedAccount;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Enter the device code shown during hub setup'**
  String get addHubEnterDeviceCodeShown;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Device code'**
  String get addHubDeviceCode;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get addHubFind;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'6 characters, no 0, 1, I, L or O. Shown on the hub\'s setup page.'**
  String get addHubCodeHelp;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Looking up the device code…'**
  String get addHubLookingUpDeviceCode;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Enter the device code above and tap Find.'**
  String get addHubEnterDeviceCodeAbove;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'No hub found'**
  String get addHubNoHubFound;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Check the device code, and make sure the hub is powered on and connected to Wi-Fi.'**
  String get addHubCheckDeviceCodeMake;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Registered recently'**
  String get addHubRegisteredRecently;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Registered just now'**
  String get addHubRegisteredJustNow;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text. {inMinutes} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Registered {inMinutes}m ago'**
  String addHubRegisteredMinutesAgo(int inMinutes);

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text. {inHours} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Registered {inHours}h ago'**
  String addHubRegisteredHoursAgo(int inHours);

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text. {inDays} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Registered {inDays}d ago'**
  String addHubRegisteredDaysAgo(int inDays);

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Aqua Drops Hub'**
  String get addHubAquaDropsHub;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get addHubReady;

  /// Name used when a hub has no name
  ///
  /// In en, this message translates to:
  /// **'My Tank'**
  String get defaultHubName;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Not signed in.'**
  String get addHubNotSigned;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): error message
  ///
  /// In en, this message translates to:
  /// **'Device no longer exists.'**
  String get addHubDeviceNoLongerExists;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'This hub was just claimed by another user. Please search again.'**
  String get addHubHubWasJustClaimed;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): title
  ///
  /// In en, this message translates to:
  /// **'Claim this hub'**
  String get addHubClaimHub;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Device Name'**
  String get addHubDeviceName;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): hint text in an input
  ///
  /// In en, this message translates to:
  /// **'e.g. Rooftop Tank'**
  String get addHubEGRooftopTank;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Device name is required'**
  String get addHubDeviceNameRequired;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Location (optional)'**
  String get addHubLocationOptional;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): hint text in an input
  ///
  /// In en, this message translates to:
  /// **'e.g. Building A, 3rd Floor'**
  String get addHubEGBuilding3rd;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Claim Hub'**
  String get addHubClaimButton;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'On your phone, connect to that hotspot (password Aquadrops@123). The setup page opens by itself (or open http://192.168.4.1 in your browser).'**
  String get addHubPhoneConnectThatHotspot;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Pick your home Wi-Fi, enter its password and tap Save.'**
  String get addHubPickHomeWiFi;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Note the 6-character device code shown on the setup page.'**
  String get addHubNote6CharacterDevice;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'Reconnect your phone to your home Wi-Fi or mobile data, wait about a minute, then enter the device code here and tap Find.'**
  String get addHubReconnectPhoneHomeWi;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): text
  ///
  /// In en, this message translates to:
  /// **'If the hotspot comes back, the password was wrong · connect to it again and re-enter it. Hold the hub\'s BOOT button for 10 seconds to start Wi-Fi setup over.'**
  String get addHubIfHotspotComesBack;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): title
  ///
  /// In en, this message translates to:
  /// **'Set up a new hub'**
  String get addHubSetUpNewHub;

  /// Add Hub sheet (find, claim, Wi-Fi setup steps): title
  ///
  /// In en, this message translates to:
  /// **'New hub? Connect it to Wi-Fi first'**
  String get addHubNewHubConnectWi;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Open Well'**
  String get homeOpenWell;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'UG Tank'**
  String get homeUgTank;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Borewell'**
  String get homeBorewell;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'River'**
  String get homeRiver;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Municipal'**
  String get homeMunicipal;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Overhead Tank'**
  String get homeOverheadTank;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Rainwater'**
  String get homeRainwater;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get homeCustom;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'No device assigned'**
  String get homeNoDeviceAssigned;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Contact your administrator.'**
  String get homeContactAdministrator;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Waiting for first reading…'**
  String get homeWaitingFirstReading;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Hub will connect once powered on.'**
  String get homeHubWillConnectOnce;

  /// Home screen: label
  ///
  /// In en, this message translates to:
  /// **'Hub'**
  String get homeHub;

  /// Home screen: text. {nodeSignal} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Node signal: {nodeSignal}'**
  String homeNodeSignal(String nodeSignal);

  /// Bottom navigation tab
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation tab / page title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'WATER SYSTEM'**
  String get homeWaterSystemHeader;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Last known level · hub offline'**
  String get homeLastKnownLevelHub;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'SUBMERSIBLE PUMP'**
  String get homeSubmersiblePumpHeader;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR / PUMP'**
  String get homeMotorPumpHeader;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get homeRunning;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Water Source'**
  String get homeWaterSource;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Level monitoring off'**
  String get homeLevelMonitoringOff;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'My Hub'**
  String get homeMyHub;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get homeIdle;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get homeStarting;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get homeStopping;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Cooldown'**
  String get homeCooldown;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Fault'**
  String get homeFault;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Standby'**
  String get homeStandby;

  /// Home screen: label
  ///
  /// In en, this message translates to:
  /// **'No node'**
  String get homeNoNode;

  /// Home screen: label
  ///
  /// In en, this message translates to:
  /// **'Float fault'**
  String get homeFloatFault;

  /// Home screen: title
  ///
  /// In en, this message translates to:
  /// **'OVERHEAD TANK'**
  String get homeOverheadTankHeader;

  /// Home screen: title
  ///
  /// In en, this message translates to:
  /// **'UG TANK'**
  String get homeUgTankHeader;

  /// Home tank info block: float switch check result
  ///
  /// In en, this message translates to:
  /// **'{state, select, ok{Floats OK} wrong{Floats wrong} other{Floats: no data}}'**
  String homeFloatsState(String state);

  /// Short status word: everything is fine
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Start'**
  String get homeMotorStart;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Motor Stop'**
  String get homeMotorStop;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Return to Auto'**
  String get homeReturnAuto;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'Clear Fault'**
  String get homeClearFault;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'cooling down'**
  String get homeCoolingDown;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'motor fault'**
  String get homeMotorFault;

  /// Home screen: text
  ///
  /// In en, this message translates to:
  /// **'motor is stopping'**
  String get homeMotorStopping;

  /// Home: command progress chip
  ///
  /// In en, this message translates to:
  /// **'{command} · Sending…'**
  String homeCmdSending(String command);

  /// Home screen: label
  ///
  /// In en, this message translates to:
  /// **'Command failed to send'**
  String get homeCommandFailedSend;

  /// Home: command waiting for the hub
  ///
  /// In en, this message translates to:
  /// **'{command} · Pending…'**
  String homeCmdPending(String command);

  /// Home: command finished
  ///
  /// In en, this message translates to:
  /// **'{command} · Done'**
  String homeCmdDone(String command);

  /// Home: command failed; {reason} is empty or ": <hub reason in English>"
  ///
  /// In en, this message translates to:
  /// **'{command} · Failed{reason}'**
  String homeCmdFailed(String command, String reason);

  /// Home: command expired
  ///
  /// In en, this message translates to:
  /// **'{command} · Expired (hub offline?)'**
  String homeCmdExpired(String command);

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'WATER TODAY'**
  String get homeMotorWaterTodayHeader;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Last 24 h'**
  String get homeMotorLast24H;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get homeMotorFilled;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get homeMotorUsed;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Level range'**
  String get homeMotorLevelRange;

  /// Home > motor card / water today: text. {cap} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Logic-based consumption estimate from the tank level sensors · tank size {cap} L'**
  String homeMotorWaterEstimate(String cap);

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Logic-based consumption estimate from the tank level sensors · set the tank size in Settings for litres'**
  String get homeMotorWaterEstimateNoSize;

  /// Home > motor card / water today: title
  ///
  /// In en, this message translates to:
  /// **'Motor is resting'**
  String get homeMotorMotorResting;

  /// Home > motor card / water today: help note
  ///
  /// In en, this message translates to:
  /// **'After every run the motor takes a short rest. This protects it from overheating and from starting again and again.'**
  String get homeMotorAfterEveryRunMotor;

  /// Home > motor card / water today: title
  ///
  /// In en, this message translates to:
  /// **'Motor is starting'**
  String get homeMotorMotorStarting;

  /// Home > motor card / water today: help note
  ///
  /// In en, this message translates to:
  /// **'Waiting for the motor to draw current. This takes a few seconds.'**
  String get homeMotorWaitingMotorDrawCurrent;

  /// Home > motor card / water today: title
  ///
  /// In en, this message translates to:
  /// **'Motor is stopping'**
  String get homeMotorMotorStopping;

  /// Home > motor card / water today: help note
  ///
  /// In en, this message translates to:
  /// **'It will rest for a short time before it can start again.'**
  String get homeMotorWillRestShortTime;

  /// Home > motor card / water today: title
  ///
  /// In en, this message translates to:
  /// **'Motor fault'**
  String get homeMotorMotorFault;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'The hub stopped the motor to keep it safe. Check the motor and wiring, then clear the fault.'**
  String get homeMotorHubStoppedMotorKeep;

  /// Home > motor card / water today: label
  ///
  /// In en, this message translates to:
  /// **'Clear Fault'**
  String get homeMotorClearFault;

  /// Home > motor card / water today: text
  ///
  /// In en, this message translates to:
  /// **'Ready to start again shortly'**
  String get homeMotorReadyStartAgainShortly;

  /// Home > motor resting: countdown, {time} like 3:05
  ///
  /// In en, this message translates to:
  /// **'Ready to start in {time}'**
  String homeMotorReadyIn(String time);

  /// Home > motor card / water today: toast message
  ///
  /// In en, this message translates to:
  /// **'Scanning for tank nodes…'**
  String get homeMotorScanningTankNodes;

  /// Toast: node scan failed; {reason} is empty or ": <hub reason in English>"
  ///
  /// In en, this message translates to:
  /// **'Scan failed{reason}'**
  String homeMotorScanFailed(String reason);

  /// Home > motor card / water today: toast message
  ///
  /// In en, this message translates to:
  /// **'Node paired'**
  String get homeMotorNodePaired;

  /// Toast: node pairing failed; {reason} is empty or ": <hub reason in English>"
  ///
  /// In en, this message translates to:
  /// **'Pairing failed{reason}'**
  String homeMotorPairingFailed(String reason);

  /// Error when a command got no answer
  ///
  /// In en, this message translates to:
  /// **'The hub did not answer. Is it online?'**
  String get hubDidNotAnswer;

  /// Snackbar when a command could not be sent; {error} is technical (stays English)
  ///
  /// In en, this message translates to:
  /// **'Could not send: {error}'**
  String couldNotSend(String error);

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'TANK NODE'**
  String get nodeTankNodeHeader;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Tank node paired'**
  String get nodeTankNodePaired;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'No tank node paired yet'**
  String get nodeNoTankNodePaired;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Node status unknown'**
  String get nodeNodeStatusUnknown;

  /// Settings > Tank Node (scan, pair, signal): label
  ///
  /// In en, this message translates to:
  /// **'Scan for a new node'**
  String get nodeScanNewNode;

  /// Settings > Tank Node (scan, pair, signal): label
  ///
  /// In en, this message translates to:
  /// **'Scan for nodes'**
  String get nodeScanNodes;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'The hub must be online to scan.'**
  String get nodeHubMustOnlineScan;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Scanning (about 30 s). Power on the tank node now.'**
  String get nodeScanningAbout30S;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Nodes found'**
  String get nodeNodesFound;

  /// Settings > Tank Node (scan, pair, signal): title
  ///
  /// In en, this message translates to:
  /// **'Replace tank node?'**
  String get nodeReplaceTankNode;

  /// Settings > Tank Node: replace confirm dialog. {oldId} is a node id like 327BAC61 or the words "currently paired"
  ///
  /// In en, this message translates to:
  /// **'Replace node {oldId} with {newId}? The old node will stop reporting.'**
  String nodeReplaceConfirmBody(String oldId, String newId);

  /// Used inside the replace-node dialog when the old node id is unknown
  ///
  /// In en, this message translates to:
  /// **'currently paired'**
  String get nodeCurrentlyPaired;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get nodeReplace;

  /// Settings > Tank Node (scan, pair, signal): text. {id} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Node {nodeId}'**
  String nodeIdLabel(String nodeId);

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Signal unknown'**
  String get nodeSignalUnknown;

  /// Settings > Tank Node (scan, pair, signal): text. {rssi} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Signal {rssi} dBm'**
  String nodeSignalDbm(String rssi);

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get nodePair;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get nodeGood;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get nodeWeak;

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'No signal'**
  String get nodeNoSignal;

  /// Node signal: signal-to-noise ratio (keep SNR and dB)
  ///
  /// In en, this message translates to:
  /// **'SNR {snr} dB'**
  String nodeSnr(String snr);

  /// Settings > Tank Node (scan, pair, signal): text
  ///
  /// In en, this message translates to:
  /// **'TANK NODE SIGNAL'**
  String get nodeTankNodeSignalHeader;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor idle'**
  String get homeMotorMotorIdle;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get homeMotorStarting;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor running'**
  String get homeMotorMotorRunning;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get homeMotorStoppingShort;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor resting'**
  String get homeMotorRestingState;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor control is off in Settings'**
  String get homeMotorMotorControlOffSettings;

  /// Reason a button is disabled
  ///
  /// In en, this message translates to:
  /// **'Hub is offline'**
  String get hubIsOffline;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Auto mode · level-based control'**
  String get homeMotorAutoModeLevelBased;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Stopping · please wait'**
  String get homeMotorStoppingPleaseWait;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Resting · ready to start soon'**
  String get homeMotorRestingReadyStartSoon;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Fault · see the message below'**
  String get homeMotorFaultSeeMessageBelow;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Waiting for the current sensor'**
  String get homeMotorWaitingCurrentSensor;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'High current · motor is overloaded'**
  String get homeMotorHighCurrentMotorOverloaded;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor is running normally'**
  String get homeMotorMotorRunningNormally;

  /// Home > motor card: running time
  ///
  /// In en, this message translates to:
  /// **'Running normally · {duration}'**
  String homeMotorRunningFor(String duration);

  /// Home > motor card: time from motor start until water touched the inlet sensor
  ///
  /// In en, this message translates to:
  /// **'Water reached the tank in {duration}'**
  String fillWaterReached(String duration);

  /// Home > motor card: live timer since water touched the inlet sensor
  ///
  /// In en, this message translates to:
  /// **'Filling for {duration}'**
  String fillFilling(String duration);

  /// Home > motor card: estimated minutes until the tank is full
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min left'**
  String fillTimeLeft(String minutes);

  /// History > run row: time for water to reach the tank
  ///
  /// In en, this message translates to:
  /// **'Water in {duration}'**
  String historyWaterIn(String duration);

  /// History > run row: time spent filling after water arrived
  ///
  /// In en, this message translates to:
  /// **'Filling {duration}'**
  String historyFillFor(String duration);

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Motor is off · no current'**
  String get homeMotorMotorOffNoCurrent;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Low current'**
  String get homeMotorLowCurrent;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'CURRENT · 3 PHASE'**
  String get homeMotorCurrent3PhaseHeader;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR CURRENT'**
  String get homeMotorMotorCurrentHeader;

  /// Home > motor card: text. {ctOverloadThresholdAmps} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'  ·  Safe limit below {ctOverloadThresholdAmps} A'**
  String homeMotorSafeLimitBelow(String ctOverloadThresholdAmps);

  /// Home > motor card: label
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get homeMotorOffButton;

  /// Home > motor card: label
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get homeMotorOnButton;

  /// Home > motor card: title
  ///
  /// In en, this message translates to:
  /// **'Stop the motor?'**
  String get homeMotorStopMotor;

  /// Home > motor card: title
  ///
  /// In en, this message translates to:
  /// **'Start the motor?'**
  String get homeMotorStartMotor;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'The motor will be switched off now.'**
  String get homeMotorMotorWillSwitchedOff;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Make sure the source has water. The motor will be switched on now.'**
  String get homeMotorMakeSureSourceHas;

  /// Home > motor card: label
  ///
  /// In en, this message translates to:
  /// **'MOTOR · LAST 24 H'**
  String get homeMotorMotorLast24HHeader;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get homeMotorLoading;

  /// Home > Motor last 24 h tile: number of motor runs
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 run} other{{count} runs}}'**
  String homeMotorRunsCount(int count);

  /// Home > motor card: label
  ///
  /// In en, this message translates to:
  /// **'PEAK CURRENT'**
  String get homeMotorPeakCurrentHeader;

  /// Home > motor card: text. {ctOverloadThresholdAmps} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Limit {ctOverloadThresholdAmps} A'**
  String homeMotorLimit(String ctOverloadThresholdAmps);

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'⚡ Auto'**
  String get homeMotorAuto;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'✋ Manual'**
  String get homeMotorManual;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Data may be outdated'**
  String get homeMotorDataMayOutdated;

  /// Home > motor card: text
  ///
  /// In en, this message translates to:
  /// **'Device offline · showing last reading'**
  String get homeMotorDeviceOfflineShowingLast;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'appearance theme light dark mode system display colour color night'**
  String get settingsAppearanceThemeLightDark;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'water source type borewell well municipal supply tanker custom name'**
  String get settingsWaterSourceTypeBorewell;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'overhead tank oht top tank size volume capacity litres liters float floats level levels percent threshold motor start stop minimum maximum'**
  String get settingsOverheadTankOhtTop;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'underground tank ug sump size volume capacity litres liters float floats top middle bottom level monitoring'**
  String get settingsUndergroundTankUgSump;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'operating mode auto automatic manual status only local control'**
  String get settingsOperatingModeAutoAutomatic;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'motor settings protection control enabled lock cooldown rest max run time level not rising no rise inlet no water check wait grace start motor type phase single three pump'**
  String get settingsMotorSettingsProtectionControl;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'tank node scan pair paired sensor link check signal radio noise strength rssi snr quality replace offline'**
  String get settingsTankNodeScanPair;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'hub firmware update upgrade ota version install'**
  String get settingsHubFirmwareUpdateUpgrade;

  /// Settings search: space-separated words that find this settings page. Translate the words, and keep the English ones too so English search still works
  ///
  /// In en, this message translates to:
  /// **'alert alerts rules notification notifications phone push test low level overload current amps offline tank node beep buzzer sound siren'**
  String get settingsAlertAlertsRulesNotification;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Water Source'**
  String get settingsWaterSource;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Overhead Tank'**
  String get settingsOverheadTank;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Underground Tank'**
  String get settingsUndergroundTank;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Operating Mode'**
  String get settingsOperatingMode;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor Settings'**
  String get settingsMotorSettings;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Tank Node'**
  String get settingsTankNode;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Hub Firmware'**
  String get settingsHubFirmware;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Alert Rules'**
  String get settingsAlertRules;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get settingsUnsavedChanges;

  /// Settings: dialog / snackbar text
  ///
  /// In en, this message translates to:
  /// **'Some settings were changed but not saved. What would you like to do?'**
  String get settingsSomeSettingsWereChanged;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get settingsStay;

  /// Button: throw away unsaved settings
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Save all'**
  String get settingsSaveAll;

  /// Settings: validation warning
  ///
  /// In en, this message translates to:
  /// **'Overhead tank capacity must be greater than 0'**
  String get settingsOverheadTankCapacityMust;

  /// Settings: validation warning
  ///
  /// In en, this message translates to:
  /// **'Enter a custom source name'**
  String get settingsEnterCustomSourceName;

  /// Settings: validation warning
  ///
  /// In en, this message translates to:
  /// **'UG levels: bottom < middle < 100 (e.g. 20 / 50 / 100)'**
  String get settingsUgLevelsBottomMiddle;

  /// Settings: validation warning. {overloadMinAmps}, {overloadMaxAmps} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Motor overload must be between {overloadMinAmps} and {overloadMaxAmps} A'**
  String settingsMotorOverloadMustBetween(
    String overloadMinAmps,
    String overloadMaxAmps,
  );

  /// Settings: validation warning
  ///
  /// In en, this message translates to:
  /// **'Motor ON level must be below the motor OFF level'**
  String get settingsMotorLevelMustBelow;

  /// Settings: dialog / snackbar text. {message} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Save failed: {message}'**
  String settingsSaveFailed(String message);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get settingsSaving;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'All changes saved'**
  String get settingsAllChangesSaved;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes'**
  String get settingsYouHaveUnsavedChanges;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'No changes'**
  String get settingsNoChanges;

  /// Settings: text. {last} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Last saved today at {last}'**
  String settingsLastSavedTodayAt(String last);

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get settingsRecommended;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get settingsSavingButton;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingsSaved;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSave;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Tanks and water source'**
  String get settingsTanksWaterSource;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Motor and control'**
  String get settingsMotorControl;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Alerts and notifications'**
  String get settingsAlertsNotifications;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Tank node and link'**
  String get settingsTankNodeLink;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Hub and app'**
  String get settingsHubApp;

  /// Settings: text. {ugTankCapacityLitres} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **' · Ground {ugTankCapacityLitres} L'**
  String settingsSummaryGround(String ugTankCapacityLitres);

  /// Settings: text. {label}, {tankCapacityLitres}, {ug} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'{source} · Roof {roofLitres} L{ground}'**
  String settingsSummaryTanks(String source, String roofLitres, String ground);

  /// Settings: text. {minLevelPercent}, {maxLevelPercent} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Auto · starts at {minLevelPercent}%, stops at {maxLevelPercent}%'**
  String settingsAutoStartsAtStops(
    String minLevelPercent,
    String maxLevelPercent,
  );

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Manual · you use the ON and OFF buttons'**
  String get settingsManualYouUseOff;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Status only · no motor control'**
  String get settingsStatusOnlyNoMotor;

  /// Settings: text. {alertLowLevelPct}, {alertMotorOverloadAmps}, {alertOfflineMinutes} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Low level {alertLowLevelPct}% · overload {alertMotorOverloadAmps} A · offline {alertOfflineMinutes} min'**
  String settingsLowLevelOverloadOffline(
    String alertLowLevelPct,
    String alertMotorOverloadAmps,
    String alertOfflineMinutes,
  );

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Paired · run a link check here'**
  String get settingsPairedRunLinkCheck;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Not paired yet · scan and pair'**
  String get settingsNotPairedYetScan;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Light, dark or follow phone'**
  String get settingsLightDarkFollowPhone;

  /// Settings: text. {capacityLitres} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'{capacityLitres} L · float levels and motor logic'**
  String settingsOhtSummary(String capacityLitres);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Monitoring on · 3 floats'**
  String get settingsMonitoring3Floats;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Monitoring off'**
  String get settingsMonitoringOff;

  /// Operating mode name
  ///
  /// In en, this message translates to:
  /// **'Status only'**
  String get modeStatusOnly;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Control, protection and motor type'**
  String get settingsControlProtectionMotorType;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Scan, pair and check the tank node link'**
  String get settingsScanPairCheckTank;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'What you get notified about'**
  String get settingsWhatYouGetNotified;

  /// Settings: validation warning
  ///
  /// In en, this message translates to:
  /// **'Save or discard your changes in Motor and control first'**
  String get settingsSaveDiscardChangesMotor;

  /// Settings: dialog / snackbar text. {message} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Could not save: {message}'**
  String settingsCouldNotSave(String message);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'QUICK SETTINGS'**
  String get settingsQuickSettingsHeader;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Motor control is off. Change it under Motor and control.'**
  String get settingsMotorControlOffChange;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Auto mode'**
  String get settingsAutoMode;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'The system runs the motor by tank level'**
  String get settingsSystemRunsMotorBy;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'You run the motor with the ON and OFF buttons'**
  String get settingsYouRunMotorWith;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Switch to Auto mode?'**
  String get settingsSwitchAutoMode;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Switch to Manual mode?'**
  String get settingsSwitchManualMode;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'The system will start and stop the motor by itself, based on the tank level.'**
  String get settingsSystemWillStartStop;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Automatic control stops. You will use the ON and OFF buttons.'**
  String get settingsAutomaticControlStopsYou;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Motor control'**
  String get settingsQuickMotorControl;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Turn off to lock all motor commands'**
  String get settingsTurnOffLockAll;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Lock motor control?'**
  String get settingsLockMotorControl;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'The motor cannot be started or stopped from the app until you turn this back on.'**
  String get settingsMotorCannotStartedStopped;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Beep when tank node is offline'**
  String get settingsBeepWhenTankNode;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Motor fault beeps always stay on'**
  String get settingsMotorFaultBeepsAlways;

  /// Snackbar when a setting could not be saved; {error} is technical (stays English)
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String couldNotSave(String error);

  /// Settings: tooltip
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get settingsBack;

  /// Settings: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearchSettings;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'No settings match your search'**
  String get settingsNoSettingsMatchSearch;

  /// Button / tooltip
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOutCapital;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Version and updates'**
  String get settingsVersionUpdates;

  /// Settings: text. {otaProgress} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Updating… {otaProgress}%'**
  String settingsUpdating(String otaProgress);

  /// Settings: text. {firmwareVersion}, {version} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'v{firmwareVersion} · Update available v{version}'**
  String settingsFirmwareUpdateAvailable(
    String firmwareVersion,
    String version,
  );

  /// Settings: text. {firmwareVersion} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'v{firmwareVersion} · No updates yet'**
  String settingsFirmwareNoUpdatesYet(String firmwareVersion);

  /// Settings: text. {firmwareVersion} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'v{firmwareVersion} · Up to date'**
  String settingsFirmwareUpToDate(String firmwareVersion);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'WATER SOURCE'**
  String get settingsWaterSourceHeader;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Water Source Type'**
  String get settingsWaterSourceType;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'The underground tank’s size and float levels are set in the Underground Tank menu. The overhead tank size is in the Overhead Tank menu.'**
  String get settingsUndergroundTankSSize;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Save this, then an Underground Tank menu appears for its size and float levels.'**
  String get settingsSaveThenUndergroundTank;

  /// Settings: help note
  ///
  /// In en, this message translates to:
  /// **'Underground tank monitoring is only for the UG Tank source. It switches off when you save another source.'**
  String get settingsUndergroundTankMonitoringOnly;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Custom source name'**
  String get settingsCustomSourceName;

  /// Settings: hint text in an input
  ///
  /// In en, this message translates to:
  /// **'e.g. River pump, Roof tank…'**
  String get settingsEGRiverPump;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'OVERHEAD TANK SIZE'**
  String get settingsOverheadTankSizeHeader;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Overhead Tank Capacity'**
  String get settingsOverheadTankCapacity;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Overhead tank full (100%)'**
  String get settingsOhtFullHint;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor ON threshold'**
  String get settingsMotorOnThreshold;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor OFF threshold'**
  String get settingsMotorOffThreshold;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'UNDERGROUND TANK'**
  String get settingsUndergroundTankHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Enable UG tank monitoring'**
  String get settingsEnableUgTankMonitoring;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'UG tank uses 3 float switches wired to the hub (bottom → top). Empty UG stops the motor.'**
  String get settingsUgFloatsNote;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Underground Tank Capacity'**
  String get settingsUndergroundTankCapacity;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'UG level steps (3 floats)'**
  String get settingsUgLevelSteps;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Bottom float'**
  String get settingsBottomFloat;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Middle float'**
  String get settingsMiddleFloat;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Top float'**
  String get settingsTopFloat;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'UG LEVEL'**
  String get settingsUgLevelHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'No reading'**
  String get settingsNoReading;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'UG VOLUME'**
  String get settingsUgVolumeHeader;

  /// Settings: text. {cap} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'of {cap} L'**
  String settingsUgVolumeOf(String cap);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'LEVEL CONFIGURATION'**
  String get settingsLevelConfigurationHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'3-Level'**
  String get settings3Level;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'4-Level'**
  String get settings4Level;

  /// Settings: text. {n} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Float {float} has never been wet. If the tank has been full since pairing, check its wiring.'**
  String settingsFloatNeverWet(String float);

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR THRESHOLDS'**
  String get settingsMotorThresholdsHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor starts when level falls to:'**
  String get settingsMotorStartsWhenLevel;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor stops when level reaches:'**
  String get settingsMotorStopsWhenLevel;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'OPERATING MODE'**
  String get settingsOperatingModeHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'⚡  Auto'**
  String get settingsAuto;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Hub controls motor automatically based on level thresholds'**
  String get settingsHubControlsMotorAutomatically;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'✋  Manual'**
  String get settingsManual;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Control the motor manually from the app'**
  String get settingsControlMotorManuallyFrom;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'👁️  Status only'**
  String get settingsStatusOnly;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Monitor water level only · no motor control'**
  String get settingsMonitorWaterLevelOnly;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR SETTINGS'**
  String get settingsMotorSettingsHeader;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Motor control enabled'**
  String get settingsMotorControlEnabled;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Disable to lock out all motor commands'**
  String get settingsDisableLockOutAll;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Hub button: hold for 3 seconds to start / stop the motor (manual mode).'**
  String get settingsHubButtonNote;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Cooldown period'**
  String get settingsCooldownPeriod;

  /// Settings: help note
  ///
  /// In en, this message translates to:
  /// **'The motor rests this long after every run, in Auto and Manual. After a power cut it also waits at least 3 minutes before starting.'**
  String get settingsMotorRestsLongAfter;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Max run time'**
  String get settingsMaxRunTime;

  /// Settings: help note
  ///
  /// In en, this message translates to:
  /// **'The motor stops with a fault if it runs longer than this.'**
  String get settingsMotorStopsWithFault;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Level not rising: automatic'**
  String get settingsLevelNotRisingAutomatic;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'The hub learns the normal fill speed'**
  String get settingsHubLearnsNormalFill;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Fault if one level step takes longer than the time below'**
  String get settingsFaultIfOneLevel;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'No-rise time'**
  String get settingsNoRiseTime;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Inlet no-water check'**
  String get settingsInletNoWaterCheck;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'Stop the motor if no water reaches the tank inlet'**
  String get settingsStopMotorIfNo;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Wait time'**
  String get settingsWaitTime;

  /// Settings: help note
  ///
  /// In en, this message translates to:
  /// **'How long water may take to reach the inlet after the motor starts (longer pipe = longer wait).'**
  String get settingsHowLongWaterMay;

  /// Settings: label
  ///
  /// In en, this message translates to:
  /// **'Start grace'**
  String get settingsStartGrace;

  /// Settings: help note
  ///
  /// In en, this message translates to:
  /// **'Electrician setting. During the first seconds of a run the overload alarm only trips at 3× the overload value (motor start current). Leave at 5 s unless your electrician says otherwise.'**
  String get settingsElectricianSettingDuringFirst;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR TYPE'**
  String get settingsMotorTypeHeader;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Single phase'**
  String get settingsSinglePhase;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Three phase'**
  String get settingsThreePhase;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'1 CT sensor'**
  String get settings1CtSensor;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'3 CT sensors'**
  String get settings3CtSensors;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Motor current is read from CT 1 only.'**
  String get settingsMotorCurrentReadFrom;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Clamp one CT on each phase (L1, L2, L3). The app shows all three currents and the motor stops on phase loss or imbalance.'**
  String get settingsClampOneCtEach;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'ALERT RULES'**
  String get settingsAlertRulesHeader;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Low Level Alert (%)'**
  String get settingsLowLevelAlert;

  /// Settings: help text under an input
  ///
  /// In en, this message translates to:
  /// **'Send alert when level drops below this %'**
  String get settingsSendAlertWhenLevel;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Motor Overload (A)'**
  String get settingsMotorOverload;

  /// Settings: help text under an input
  ///
  /// In en, this message translates to:
  /// **'Alert when motor current exceeds this (0.5–200 A)'**
  String get settingsAlertWhenMotorCurrent;

  /// Settings: input label
  ///
  /// In en, this message translates to:
  /// **'Offline Alert (minutes)'**
  String get settingsOfflineAlertMinutes;

  /// Settings: help text under an input
  ///
  /// In en, this message translates to:
  /// **'Send alert when hub is silent for this many minutes'**
  String get settingsSendAlertWhenHub;

  /// Settings: title
  ///
  /// In en, this message translates to:
  /// **'The alert still shows in the app. Motor fault beeps always stay on. Changes right away.'**
  String get settingsAlertStillShowsApp;

  /// Settings: text
  ///
  /// In en, this message translates to:
  /// **'Level markers preview'**
  String get settingsLevelMarkersPreview;

  /// Settings: text. {minLevel} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Motor ON at {minLevel}%'**
  String settingsMotorOnAt(String minLevel);

  /// Settings: text. {maxLevel} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Motor OFF at {maxLevel}%'**
  String settingsMotorOffAt(String maxLevel);

  /// Settings: text. {minLevel}, {maxLevel} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Motor runs between {minLevel}%–{maxLevel}%'**
  String settingsMotorRunsBetween(String minLevel, String maxLevel);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Waiting for the hub…'**
  String get firmwareWaitingHub;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Firmware version unknown'**
  String get firmwareFirmwareVersionUnknown;

  /// Settings > Hub Firmware card: text. {current} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Firmware v{current}'**
  String firmwareVersionLabel(String current);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get firmwareUpToDate;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'No update available right now. When a new hub firmware is released, it will show up here.'**
  String get firmwareNoUpdateAvailableRight;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Motor is running · stop it first'**
  String get firmwareMotorRunningStopFirst;

  /// Settings > Hub Firmware card: text. {version} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Update available · v{version}'**
  String firmwareUpdateAvailable(String version);

  /// Settings > Hub Firmware card: label
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get firmwareStarting;

  /// Settings > Hub Firmware card: label. {version} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Update to v{version}'**
  String firmwareUpdateToButton(String version);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get firmwareDownloading;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Installing'**
  String get firmwareInstalling;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Restarting'**
  String get firmwareRestarting;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get firmwareChecking;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Updating the hub…'**
  String get firmwareUpdatingHub;

  /// Settings > Hub Firmware card: text. {otaTargetVersion} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Updating to v{otaTargetVersion}…'**
  String firmwareUpdatingTo(String otaTargetVersion);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Please wait…'**
  String get firmwarePleaseWait;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Keep the hub powered. The motor is locked during the update.'**
  String get firmwareKeepHubPoweredMotor;

  /// Settings > Hub Firmware card: text. {otaTargetVersion} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Updated to v{otaTargetVersion}'**
  String firmwareUpdatedTo(String otaTargetVersion);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Update failed · the old firmware is still running'**
  String get firmwareUpdateFailedOldFirmware;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Update rolled back · the previous firmware is running again'**
  String get firmwareUpdateRolledBackPrevious;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'The hub could not start the update'**
  String get firmwareHubCouldNotStart;

  /// Settings > Hub Firmware card: title. {version} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Update hub to v{version}?'**
  String firmwareUpdateConfirmTitle(String version);

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'The hub will download and install the update, then restart. It takes a few minutes. Keep the hub powered, and the motor cannot be used meanwhile.'**
  String get firmwareHubWillDownloadInstall;

  /// Settings > Hub Firmware card: text
  ///
  /// In en, this message translates to:
  /// **'Yes, update'**
  String get firmwareYesUpdate;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The hub could not start the check.'**
  String get linkCheckHubCouldNotStart;

  /// Settings > Tank Node > Link Check card: text. {msg} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'The hub could not start the check: {reason}. Update the hub firmware (2.6.2 or newer) in Settings, Hub Firmware.'**
  String linkCheckStartFailedOldFirmware(String reason);

  /// Settings > Tank Node > Link Check card: text. {msg} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'The hub could not start the check: {reason}'**
  String linkCheckStartFailedReason(String reason);

  /// Link check (short test): big number, messages heard
  ///
  /// In en, this message translates to:
  /// **'{heard} heard'**
  String linkCheckHeadlineHeard(String heard);

  /// Link check (short test): big number, heard of expected
  ///
  /// In en, this message translates to:
  /// **'{heard} of {expected}'**
  String linkCheckHeadlineOf(String heard, String expected);

  /// Link check result: caption under the big percentage (e.g. "97%" above it)
  ///
  /// In en, this message translates to:
  /// **'of messages arrived'**
  String get linkCheckCaption;

  /// Link check (short test): caption under the big "{heard} heard" number
  ///
  /// In en, this message translates to:
  /// **'messages, {expected} expected'**
  String linkCheckCaptionShortOver(String expected);

  /// Link check result: caption when more messages arrived than expected
  ///
  /// In en, this message translates to:
  /// **'of messages arrived ({heard} heard, {expected} expected)'**
  String linkCheckCaptionOver(String heard, String expected);

  /// Link check (short test): caption under the big "{heard} of {expected}" number
  ///
  /// In en, this message translates to:
  /// **'messages arrived'**
  String get linkCheckCaptionShort;

  /// Link check result: caption under the big %, with counts
  ///
  /// In en, this message translates to:
  /// **'of messages arrived ({heard} of {expected})'**
  String linkCheckCaptionCounts(String heard, String expected);

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Excellent link'**
  String get linkCheckExcellentLink;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Good link'**
  String get linkCheckGoodLink;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Marginal link'**
  String get linkCheckMarginalLink;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Poor link'**
  String get linkCheckPoorLink;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Node not heard'**
  String get linkCheckNodeNotHeard;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **' This was a quick check. Run it again to be sure.'**
  String get linkCheckWasQuickCheckRun;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **' The air is noisy here. Keep the hub and node away from routers, inverters and motors.'**
  String get linkCheckAirNoisyHereKeep;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The link is strong. Nothing to do.'**
  String get linkCheckLinkStrongNothingDo;

  /// Settings > Tank Node > Link Check card: text. {extra}, {quick} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'The link is healthy.{extra}{quick}'**
  String linkCheckLinkHealthy(String extra, String quick);

  /// Settings > Tank Node > Link Check card: text. {extra}, {quick} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'The link works but loses some messages. Raise the node antenna or move the hub nearer to a window.{extra}{quick}'**
  String linkCheckLinkWorksButLoses(String extra, String quick);

  /// Settings > Tank Node > Link Check card: text. {extra} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Many messages are being lost. Move the hub or the node closer, and keep the antennas upright and clear of metal.{extra}'**
  String linkCheckManyMessagesAreBeing(String extra);

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The hub heard nothing from the node. Check the node has power and is paired, then run the check again.'**
  String get linkCheckHubHeardNothingFrom;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'LINK CHECK'**
  String get linkCheckLinkCheckHeader;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Test the radio link between the hub and the tank node. It takes under a minute and does not affect the motor.'**
  String get linkCheckTestRadioLinkBetween;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get linkCheckRunAgain;

  /// Settings > Tank Node > Link Check card: label
  ///
  /// In en, this message translates to:
  /// **'Run link check'**
  String get linkCheckRunLinkCheck;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The hub must be online to run the check.'**
  String get linkCheckHubMustOnlineRun;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The last check did not finish. Run it again.'**
  String get linkCheckLastCheckDidNot;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'The hub could not run the check right now. Try again in a minute.'**
  String get linkCheckHubCouldNotRun;

  /// Settings > Tank Node > Link Check card: text. {reason} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'The hub could not run the check: {reason}'**
  String linkCheckRunFailedReason(String reason);

  /// Settings > Tank Node > Link Check card: text. {left} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Listening to the node, {left} s left. Keep the node powered and in place.'**
  String linkCheckListeningNodeSLeft(int left);

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Finishing up…'**
  String get linkCheckFinishingUp;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Signal strength'**
  String get linkCheckSignalStrength;

  /// Settings > Tank Node > Link Check card: text. {rssiMin}, {rssiMax} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'({rssiMin} to {rssiMax})'**
  String linkCheckRssiRange(String rssiMin, String rssiMax);

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Signal quality'**
  String get linkCheckSignalQuality;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Background noise'**
  String get linkCheckBackgroundNoise;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Garbled messages'**
  String get linkCheckGarbledMessages;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Node signal over time'**
  String get linkCheckNodeSignalOverTime;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Could not load the signal history.'**
  String get linkCheckCouldNotLoadSignal;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Not enough readings yet. The line appears after the hub has been running firmware 2.6.2 for a while.'**
  String get linkCheckNotEnoughReadingsYet;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'24 h ago'**
  String get linkCheck24HAgo;

  /// Link check chart: left axis label
  ///
  /// In en, this message translates to:
  /// **'{hours} h ago'**
  String linkCheckHoursAgo(String hours);

  /// Settings > Tank Node > Link Check card: text. {hm} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String linkCheckTodayAt(String time);

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get linkCheckGood;

  /// Settings > Tank Node > Link Check card: text
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get linkCheckWeak;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get motorHealthHealthy;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Keep an eye on it'**
  String get motorHealthKeepEye;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Service soon'**
  String get motorHealthServiceSoon;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Learning your motor'**
  String get motorHealthLearningMotor;

  /// Home > Motor Health card: title
  ///
  /// In en, this message translates to:
  /// **'Relearn normal current?'**
  String get motorHealthRelearnNormalCurrent;

  /// Home > Motor Health card: dialog / snackbar text
  ///
  /// In en, this message translates to:
  /// **'Use this after the motor or pump was repaired or replaced. The hub forgets what it learned and learns the normal current again over the next few runs. Motor health shows \"Learning\" until then.'**
  String get motorHealthUseAfterMotorPump;

  /// Home > Motor Health card: text
  ///
  /// In en, this message translates to:
  /// **'Relearn'**
  String get motorHealthRelearn;

  /// Home > Motor Health card: text
  ///
  /// In en, this message translates to:
  /// **'Sent. The hub will relearn over the next runs.'**
  String get motorHealthSentHubWillRelearn;

  /// Home > Motor Health card: text
  ///
  /// In en, this message translates to:
  /// **'MOTOR HEALTH'**
  String get motorHealthMotorHealthHeader;

  /// Home > Motor Health card: text. {baselineRunsLearned} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Learned {baselineRunsLearned} of 3 good runs. Health appears after a few normal runs.'**
  String motorHealthLearned3GoodRuns(String baselineRunsLearned);

  /// Home > Motor Health card: text
  ///
  /// In en, this message translates to:
  /// **'Motor current looks normal.'**
  String get motorHealthMotorCurrentLooksNormal;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Running current vs normal'**
  String get motorHealthRunningCurrentVsNormal;

  /// Home > Motor Health card: text. {baselineAmps} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'Normal for this motor: {baselineAmps} A'**
  String motorHealthNormalMotor(String baselineAmps);

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Phase balance'**
  String get motorHealthPhaseBalance;

  /// Home > Motor Health card: text. {imb} = value filled in by the app
  ///
  /// In en, this message translates to:
  /// **'{imb}% off'**
  String motorHealthOff(String imb);

  /// Home > Motor Health card: text
  ///
  /// In en, this message translates to:
  /// **'Under 10% is good. Over 20% needs a check.'**
  String get motorHealthUnder10GoodOver;

  /// Home > Motor Health card: label
  ///
  /// In en, this message translates to:
  /// **'Relearn normal current'**
  String get motorHealthRelearnButton;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Critical low water'**
  String get notifCriticalLowWater;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Tank is almost empty'**
  String get notifTankAlmostEmpty;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Underground tank empty'**
  String get notifUndergroundTankEmpty;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Nothing left to pump'**
  String get notifNothingLeftPump;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Hub offline'**
  String get notifHubOffline;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Hub stopped reporting'**
  String get notifHubStoppedReporting;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor overload'**
  String get notifMotorOverload;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor drawing too much current'**
  String get notifMotorDrawingTooMuch;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor fault'**
  String get notifMotorFault;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor stopped because of a fault'**
  String get notifMotorStoppedBecauseFault;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Running with relay off'**
  String get notifRunningWithRelayOff;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor started at the starter'**
  String get notifMotorStartedAtStarter;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Dry run'**
  String get notifDryRun;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor running without water'**
  String get notifMotorRunningWithoutWater;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Phase lost'**
  String get notifPhaseLost;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'One phase missing, motor stopped'**
  String get notifOnePhaseMissingMotor;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Current imbalance'**
  String get notifCurrentImbalance;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Phases are not sharing the load'**
  String get notifPhasesAreNotSharing;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Running current rising'**
  String get notifRunningCurrentRising;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Pump or bearings may need service'**
  String get notifPumpBearingsMayNeed;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Starting too often'**
  String get notifStartingTooOften;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Motor is cycling on and off'**
  String get notifMotorCyclingOff;

  /// Settings > Alert Rules > Phone notifications: dialog / snackbar text
  ///
  /// In en, this message translates to:
  /// **'Test sent. It should arrive in a few seconds.'**
  String get notifTestSentShouldArrive;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'PHONE NOTIFICATIONS'**
  String get notifPhoneNotificationsHeader;

  /// Settings > Alert Rules > Phone notifications: text
  ///
  /// In en, this message translates to:
  /// **'Alerts only. Normal activity like motor start or stop never sends a notification. These switches are for your account and save instantly.'**
  String get notifAlertsOnlyNormalActivity;

  /// Settings > Alert Rules > Phone notifications: title
  ///
  /// In en, this message translates to:
  /// **'Send alerts to this phone'**
  String get notifSendAlertsPhone;

  /// Settings > Alert Rules > Phone notifications: label
  ///
  /// In en, this message translates to:
  /// **'Send test notification'**
  String get notifSendTestNotification;

  /// Tank drawing: inlet probe label painted on the picture
  ///
  /// In en, this message translates to:
  /// **'{state, select, wet{Status Sensor (Wet)} other{Status Sensor (Dry)}}'**
  String tankArtStatusSensor(String state);

  /// Tank drawing (older painter): inlet probe label, first line
  ///
  /// In en, this message translates to:
  /// **'Status Sensor'**
  String get tankArtStatusSensorLabel;

  /// Tank drawing: probe is in water
  ///
  /// In en, this message translates to:
  /// **'(Wet)'**
  String get tankArtWet;

  /// Tank drawing: probe is dry
  ///
  /// In en, this message translates to:
  /// **'(Dry)'**
  String get tankArtDry;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get levelWordEmpty;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get levelWordLow;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get levelWordHalf;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get levelWordGood;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get levelWordHigh;

  /// Tank level word shown next to the %: text
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get levelWordFull;

  /// Tank level stage name: text
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get levelStageEmpty;

  /// Tank level stage name: text
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get levelStageLow;

  /// Tank level stage name: text
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get levelStageHalf;

  /// Tank level stage name: text
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get levelStageHigh;

  /// Tank level stage name: text
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get levelStageFull;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'APPEARANCE'**
  String get appearanceHeader;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appearanceSystem;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'Follows your phone’s light / dark setting.'**
  String get appearanceFollowsPhoneSLight;

  /// Settings > Appearance: text
  ///
  /// In en, this message translates to:
  /// **'Saved on this device only.'**
  String get appearanceSavedDeviceOnly;

  /// Settings block title for the language picker.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// All-caps header of the language card (matches APPEARANCE).
  ///
  /// In en, this message translates to:
  /// **'LANGUAGE'**
  String get languageHeader;

  /// Hint under the language picker.
  ///
  /// In en, this message translates to:
  /// **'Saved on your account and used on every phone you sign in on.'**
  String get languageSavedOnAccount;

  /// Settings block subtitle for the language picker.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get languageSubtitle;

  /// Home: command banner name when the command type is unknown.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get homeCmdGeneric;

  /// No description provided for @addHubPowerOnHub.
  ///
  /// In en, this message translates to:
  /// **'Power on the hub. A new hub opens its own Wi-Fi hotspot named \"AquaDrops-XXXX\".'**
  String get addHubPowerOnHub;

  /// Short duration unit, digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'{s}s'**
  String durS(String s);

  /// Short duration unit, digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'{m}m'**
  String durM(String m);

  /// Short duration unit, digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'{h}h'**
  String durH(String h);

  /// Short duration unit, digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'{m}m {s}s'**
  String durMS(String m, String s);

  /// Short duration unit, digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'{h}h {m}m'**
  String durHM(String h, String m);

  /// History range picker and period: last 24 hours
  ///
  /// In en, this message translates to:
  /// **'24 h'**
  String get historyRange24h;

  /// History range picker and period: last 7 days
  ///
  /// In en, this message translates to:
  /// **'7 d'**
  String get historyRange7d;

  /// History range picker and period: last 30 days
  ///
  /// In en, this message translates to:
  /// **'30 d'**
  String get historyRange30d;

  /// Link check: background noise is low
  ///
  /// In en, this message translates to:
  /// **'quiet'**
  String get linkNoiseQuiet;

  /// Link check: background noise is normal
  ///
  /// In en, this message translates to:
  /// **'normal'**
  String get linkNoiseNormal;

  /// Link check: background noise is high
  ///
  /// In en, this message translates to:
  /// **'noisy'**
  String get linkNoiseNoisy;

  /// Link check chart: right end of the time axis
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get linkCheckNow;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get hubLevelUnknown;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'not updating'**
  String get hubLevelStale;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'faulty'**
  String get hubLevelFault;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Motor started automatically at {level}%'**
  String hubMsgAutoStart(String level);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Motor running but the hub relay is OFF ({amps} A): contactor stuck or started at the starter. Switch it off at the starter.'**
  String hubMsgRelayOff(String amps);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Tank full ({level}%) · motor stopped'**
  String hubMsgTankFull(String level);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Water level {level}% (alert at {limit}%)'**
  String hubMsgLowWater(String level, String limit);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'No signal from tank node for {minutes} min'**
  String hubMsgNodeSilent(String minutes);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Tank level {state} near full · motor stopped'**
  String hubMsgLevelBadNearFull(String state);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Tank level {state} for 2 min · motor stopped'**
  String hubMsgLevelBad2Min(String state);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Motor started {count} times in the last hour · check floats, leaks or the min/max levels'**
  String hubMsgShortCycle(String count);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Phase currents unbalanced {percent}% · check the supply voltage or the motor winding'**
  String hubMsgImbalanceWarn(String percent);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Running current rising ({percent}% of normal), check pump or bearings'**
  String hubMsgDrift(String percent);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'UG tank empty · motor stopped'**
  String get hubMsgUgEmptyStopped;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'UG tank empty · motor blocked'**
  String get hubMsgUgEmptyBlocked;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Phase missing at start (L{phase})'**
  String hubMsgPhaseMissingStart(String phase);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'No current after start'**
  String get hubMsgNoCurrent;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Maximum run time of {minutes} min reached'**
  String hubMsgMaxRuntime(String minutes);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Overload: {amps} A, limit {limit} A'**
  String hubMsgOverload(String amps, String limit);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Current lost while running'**
  String get hubMsgCurrentLost;

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Phase lost on L{phase}'**
  String hubMsgPhaseLoss(String phase);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Phase imbalance {percent}%'**
  String hubMsgPhaseImbalanceStop(String percent);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Dry run: {amps} A, below 60% of {baseline} A'**
  String hubMsgDryRunCurrent(String amps, String baseline);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'No water at inlet for {seconds} s · dry run or motor not working'**
  String hubMsgInletDry(String seconds);

  /// Hub alert/fault text shown in the app; digits stay 0-9
  ///
  /// In en, this message translates to:
  /// **'Tank level not rising for {minutes} min · check floats, valve, pipe or pump'**
  String hubMsgNoRise(String minutes);

  /// Snackbar when the test push fails (Cloud Function missing on Spark, or offline)
  ///
  /// In en, this message translates to:
  /// **'Could not send the test notification ({code}).'**
  String notifTestFailedCode(String code);

  /// Snackbar when the test push fails (Cloud Function missing on Spark, or offline)
  ///
  /// In en, this message translates to:
  /// **'Could not send the test notification.'**
  String get notifTestFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'mr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'mr':
      return AppLocalizationsMr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
