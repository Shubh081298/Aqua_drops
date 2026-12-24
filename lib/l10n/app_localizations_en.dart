// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get signIn => 'Sign in';

  @override
  String get signInTitle => 'Sign in to your account';

  @override
  String get emailAddress => 'Email address';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get emailRequired => 'Email is required';

  @override
  String get emailInvalid => 'Enter a valid email';

  @override
  String get passwordRequired => 'Password is required';

  @override
  String get passwordMinLength => 'Minimum 6 characters';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get resetHint =>
      'Enter your registered email and we\'ll send a reset link.';

  @override
  String get cancel => 'Cancel';

  @override
  String get sendLink => 'Send Link';

  @override
  String get roleAuto => 'Your role is detected automatically';

  @override
  String get admin => 'Admin';

  @override
  String get owner => 'Owner';

  @override
  String get resetSent => 'Reset email sent · check your inbox.';

  @override
  String get resetFailed => 'Failed to send reset email.';

  @override
  String get authCouldNotCreateAccount =>
      'Could not create your account. Please try again.';

  @override
  String get authAccountWithEmailAlready =>
      'An account with this email already exists. Please sign in.';

  @override
  String get authPasswordTooWeakUse =>
      'Password is too weak. Use at least 6 characters.';

  @override
  String get authPleaseEnterValidEmail => 'Please enter a valid email address.';

  @override
  String get authSignUpNotEnabled =>
      'Sign-up is not enabled. Please contact support.';

  @override
  String get authNoInternetConnectionPlease =>
      'No internet connection. Please try again.';

  @override
  String get authSignUpFailedPlease => 'Sign up failed. Please try again.';

  @override
  String get authNoAccountFoundWith => 'No account found with this email.';

  @override
  String get authIncorrectPassword => 'Incorrect password.';

  @override
  String get authAccountHasBeenDisabled => 'This account has been disabled.';

  @override
  String get authTooManyAttemptsPlease =>
      'Too many attempts. Please try again later.';

  @override
  String get authInvalidEmailPassword => 'Invalid email or password.';

  @override
  String get authSignFailedPleaseTry => 'Sign in failed. Please try again.';

  @override
  String get accountStatusAccountSuspended => 'Account suspended';

  @override
  String get accountStatusAccountHasBeenDisabled =>
      'Your account has been disabled by the administrator. Please contact Aqua Drops support to reactivate it.';

  @override
  String get accountStatusRegistrationDeclined => 'Registration declined';

  @override
  String get accountStatusRegistrationWasNotApproved =>
      'Your registration was not approved. Please contact Aqua Drops support for help.';

  @override
  String get accountStatusWaitingApproval => 'Waiting for approval';

  @override
  String get accountStatusPendingBody =>
      'Thanks for registering! Your account is being reviewed. You will get access automatically as soon as it is approved - you can keep this screen open.';

  @override
  String get signOut => 'Sign out';

  @override
  String get loginSignedButNoProfile =>
      'Signed in, but no profile was found for this account. Please contact your administrator.';

  @override
  String get loginNoInternetConnectionCheck =>
      'No internet connection. Check your network and try again.';

  @override
  String get loginWeCouldnTLoad =>
      'We couldn\'t load your account details. Please contact your administrator.';

  @override
  String get loginSomethingWentWrongPlease =>
      'Something went wrong. Please try again.';

  @override
  String get loginWelcomeBack => 'Welcome back';

  @override
  String get loginSignAquaDropsAccount => 'Sign in to your Aqua Drops account';

  @override
  String get loginEnterPassword => 'Enter your password';

  @override
  String get loginShowPassword => 'Show password';

  @override
  String get loginHidePassword => 'Hide password';

  @override
  String get loginDonTHaveAccount => 'Don\'t have an account? ';

  @override
  String get loginCreateAccount => 'Create account';

  @override
  String get loginCopyright => '© 2026 Aqua Drops';

  @override
  String get registerCreateAccount => 'Create your account';

  @override
  String get registerStartMonitoringWaterLevels =>
      'Start monitoring your water levels today.';

  @override
  String get registerFullName => 'Full Name';

  @override
  String get registerFullNameHint => 'Shubham Kumar';

  @override
  String get registerFullNameRequired => 'Full name is required';

  @override
  String get registerEmailAddress => 'Email Address';

  @override
  String get registerEmailRequired => 'Email is required';

  @override
  String get registerEnterValidEmailAddress => 'Enter a valid email address';

  @override
  String get registerPhoneNumber => 'Phone Number';

  @override
  String get registerPhoneNumberRequired => 'Phone number is required';

  @override
  String get registerPassword => 'Password';

  @override
  String get registerMin8Characters => 'Min. 8 characters';

  @override
  String get registerPasswordRequired => 'Password is required';

  @override
  String get registerPasswordMustAtLeast =>
      'Password must be at least 8 characters';

  @override
  String get registerConfirmPassword => 'Confirm Password';

  @override
  String get registerReEnterPassword => 'Re-enter your password';

  @override
  String get registerPleaseConfirmPassword => 'Please confirm your password';

  @override
  String get registerPasswordsDoNotMatch => 'Passwords do not match';

  @override
  String get registerCreateAccountButton => 'Create Account';

  @override
  String get registerAlreadyHaveAccount => 'Already have an account? ';

  @override
  String get registerSignInLink => 'Sign In';

  @override
  String get registerNewAccountsRequireAdministrator =>
      'New accounts require administrator approval before access is granted.';

  @override
  String get splashPoweredBy => 'Powered by ';

  @override
  String get signOutDialogSignOut => 'Sign out?';

  @override
  String get signOutDialogYouWillNeedSign =>
      'You will need to sign in again to use the app.';

  @override
  String get no => 'No';

  @override
  String get yes => 'Yes';

  @override
  String get alertsErrorAlertNotFound => 'Alert not found';

  @override
  String get alertsErrorOnlyResolvedAlertsCan =>
      'Only resolved alerts can be cleared';

  @override
  String get deviceMotorLevelMustBelow =>
      'Motor ON level must be below the motor OFF level';

  @override
  String deviceMotorOverloadMustBetween(
    String overloadMinAmps,
    String overloadMaxAmps,
  ) {
    return 'Motor overload must be between $overloadMinAmps and $overloadMaxAmps A';
  }

  @override
  String get deviceTankLevelPercentagesMust =>
      'Tank level percentages must rise from 1 to 100';

  @override
  String get deviceNoActivity => 'No activity';

  @override
  String get navAlerts => 'Alerts';

  @override
  String alertsActive(String activeCount) {
    return '$activeCount active';
  }

  @override
  String alertsNeedsAttentionHeader(int needs) {
    return 'NEEDS ATTENTION · $needs';
  }

  @override
  String get alertsNeedsAttention0Header => 'NEEDS ATTENTION · 0';

  @override
  String alertsEarlierHeader(int earlier) {
    return 'EARLIER · $earlier';
  }

  @override
  String get alertsClearAll => 'Clear all';

  @override
  String get alertsShowFewer => 'Show fewer';

  @override
  String alertsShowAll(int earlier) {
    return 'Show all $earlier';
  }

  @override
  String errorWithDetails(String error) {
    return 'Error: $error';
  }

  @override
  String get alertsClearResolvedAlerts => 'Clear resolved alerts?';

  @override
  String alertsClearConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resolved alerts will be removed from this list.',
      one: '1 resolved alert will be removed from this list.',
    );
    return '$_temp0 Your alert history is kept.';
  }

  @override
  String get clear => 'Clear';

  @override
  String alertsClearedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared $count alerts',
      one: 'Cleared 1 alert',
    );
    return '$_temp0';
  }

  @override
  String get alertsAll => 'All';

  @override
  String get alertsFilterActive => 'Active';

  @override
  String get alertsResolved => 'Resolved';

  @override
  String get alertsNothingNeedsAttentionSystem =>
      'Nothing needs attention. Your system is running normally.';

  @override
  String alertsLevel(String level) {
    return 'Level: $level%';
  }

  @override
  String alertsAcknowledged(String acknowledgedAt) {
    return 'Acknowledged $acknowledgedAt';
  }

  @override
  String get alertsAcknowledge => 'Acknowledge';

  @override
  String get alertsResolve => 'Resolve';

  @override
  String get alertsResolvingStopsHubBeeping =>
      'Resolving stops the hub beeping. If the problem is still there, you’ll get a new alert in 30 minutes.';

  @override
  String alertsResolvedAt(String resolvedAt) {
    return 'Resolved $resolvedAt';
  }

  @override
  String get alertsHubHasSwitchedIts =>
      'The hub has switched its relay off, but the motor is still drawing current. Switch the motor off at the starter / main switch now.';

  @override
  String get alertsCriticalLowWater => 'Critical Low Water';

  @override
  String get alertsMotorAutoStarted => 'Motor Auto-Started';

  @override
  String get alertsTankFull => 'Tank Full';

  @override
  String get alertsDryRunDetected => 'Dry Run Detected';

  @override
  String get alertsHubOffline => 'Hub Offline';

  @override
  String get alertsMotorOverload => 'Motor Overload';

  @override
  String get alertsSwitchOffAtStarter => 'Switch off at the starter';

  @override
  String get alertsMotorFault => 'Motor Fault';

  @override
  String get alertsUndergroundTankEmpty => 'Underground Tank Empty';

  @override
  String get alertsPhaseLostMotorStopped => 'Phase Lost - Motor Stopped';

  @override
  String get alertsCurrentImbalance => 'Current Imbalance';

  @override
  String get alertsRunningCurrentRising => 'Running Current Rising';

  @override
  String get alertsMotorStartingTooOften => 'Motor Starting Too Often';

  @override
  String get alertsAlert => 'Alert';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String daysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get alertsBadgeActive => '● Active';

  @override
  String get alertsBadgeAcknowledged => '✓ Acknowledged';

  @override
  String get alertsBadgeResolved => '✓ Resolved';

  @override
  String get alertsNoActiveAlerts => 'No active alerts';

  @override
  String get alertsNoAlertsYet => 'No alerts yet';

  @override
  String get alertsSystemRunningNormally => 'Your system is running normally.';

  @override
  String get navHistory => 'History';

  @override
  String get historyMinLevel => 'Min Level';

  @override
  String get historyAvgLevel => 'Avg Level';

  @override
  String get historyMaxLevel => 'Max Level';

  @override
  String get historyReadings => 'Readings';

  @override
  String get historyMotorRuns => 'Motor Runs';

  @override
  String get historyPeriod => 'Period';

  @override
  String get historyWaterUsedPerDayHeader => 'WATER USED PER DAY';

  @override
  String get historyLast7Days => 'Last 7 days';

  @override
  String get historyLoading => 'Loading…';

  @override
  String get noReadingsYet => 'No readings yet';

  @override
  String historyAveragePerDay(String unit) {
    return ' $unit average per day';
  }

  @override
  String get historyToday => 'Today';

  @override
  String get historyLogicBasedConsumptionEstimate =>
      'Logic-based consumption estimate from the tank level sensors. Accurate to about one level step; today is partial until midnight.';

  @override
  String get historyWaterLevelTrendHeader => 'WATER LEVEL TREND';

  @override
  String get historyMotorActivityByHourHeader => 'MOTOR ACTIVITY BY HOUR';

  @override
  String get historyReadingsWithMotorRunning =>
      '% of readings with motor running';

  @override
  String get historyRecentReadingsHeader => 'RECENT READINGS';

  @override
  String historyRecordsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String get historyTime => 'Time';

  @override
  String get historyLevel => 'Level';

  @override
  String get historyMotor => 'Motor';

  @override
  String get historyCt => 'CT (A)';

  @override
  String historyMoreReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more readings',
      one: '+1 more reading',
    );
    return '$_temp0';
  }

  @override
  String get historyRun => 'Run';

  @override
  String get historyStart => 'Start';

  @override
  String get historyStop => 'Stop';

  @override
  String get historyCool => 'Cool';

  @override
  String get historyFault => 'Fault';

  @override
  String get historyIdle => 'Idle';

  @override
  String get historyNoHistoryYet => 'No history yet';

  @override
  String historyReadingsLastWillAppear(String label) {
    return 'Readings for the last $label will appear here once your hub starts logging.';
  }

  @override
  String get historyMotorRunsHeader => 'MOTOR RUNS';

  @override
  String historyFailedToLoad(String error) {
    return 'Failed to load: $error';
  }

  @override
  String get historyNoMotorRunRecords => 'No motor run records yet';

  @override
  String get modeAuto => 'Auto';

  @override
  String get historyButton => 'Button';

  @override
  String get modeManual => 'Manual';

  @override
  String historyRunAmps(String avg, String peak) {
    return 'avg $avg A$peak';
  }

  @override
  String historyRunPeak(String peak) {
    return ' · peak $peak A';
  }

  @override
  String historyTodayAt(String time) {
    return 'Today $time';
  }

  @override
  String historyYesterdayAt(String time) {
    return 'Yesterday $time';
  }

  @override
  String get addHubButton => 'Add Hub';

  @override
  String get hubListOwner => 'Owner';

  @override
  String get hubListNoDevicesYet => 'No devices yet';

  @override
  String get hubListIfHubAlreadyPowered =>
      'If your hub is already powered on and connected to Wi-Fi, tap Search to find and claim it.';

  @override
  String get hubListSearchHub => 'Search for Hub';

  @override
  String get hubListMyDevices => 'My Devices';

  @override
  String get hubListTanksHubsAtGlance => 'Your tanks and hubs at a glance';

  @override
  String hubListDevicesAssigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices assigned',
      one: '1 device assigned',
    );
    return '$_temp0';
  }

  @override
  String get hubListTapDeviceMonitorControl =>
      'Tap a device to monitor and control it';

  @override
  String get hubListOpenDashboard => 'Open dashboard';

  @override
  String get hubListIdle => 'Idle';

  @override
  String get hubListStarting => 'Starting';

  @override
  String get hubListRunning => 'Running';

  @override
  String get hubListStopping => 'Stopping';

  @override
  String get hubListCooldown => 'Cooldown';

  @override
  String get hubListFault => 'Fault ⚠';

  @override
  String get unknown => 'Unknown';

  @override
  String get online => 'Online';

  @override
  String get offline => 'Offline';

  @override
  String get hubListWaitingFirstReading => 'Waiting for first reading';

  @override
  String get addHubCodeLengthError => 'The device code has 6 characters.';

  @override
  String addHubNoHubFoundWith(String code) {
    return 'No hub found with code $code. Check the code and make sure the hub is connected to Wi-Fi.';
  }

  @override
  String get addHubHubHasNotFinished =>
      'This hub has not finished registering. Wait a minute and try again.';

  @override
  String get addHubHubAlreadyAddedAccount =>
      'This hub is already added to an account.';

  @override
  String get addHubEnterDeviceCodeShown =>
      'Enter the device code shown during hub setup';

  @override
  String get addHubDeviceCode => 'Device code';

  @override
  String get addHubFind => 'Find';

  @override
  String get addHubCodeHelp =>
      '6 characters, no 0, 1, I, L or O. Shown on the hub\'s setup page.';

  @override
  String get addHubLookingUpDeviceCode => 'Looking up the device code…';

  @override
  String get tryAgain => 'Try again';

  @override
  String get addHubEnterDeviceCodeAbove =>
      'Enter the device code above and tap Find.';

  @override
  String get addHubNoHubFound => 'No hub found';

  @override
  String get addHubCheckDeviceCodeMake =>
      'Check the device code, and make sure the hub is powered on and connected to Wi-Fi.';

  @override
  String get addHubRegisteredRecently => 'Registered recently';

  @override
  String get addHubRegisteredJustNow => 'Registered just now';

  @override
  String addHubRegisteredMinutesAgo(int inMinutes) {
    return 'Registered ${inMinutes}m ago';
  }

  @override
  String addHubRegisteredHoursAgo(int inHours) {
    return 'Registered ${inHours}h ago';
  }

  @override
  String addHubRegisteredDaysAgo(int inDays) {
    return 'Registered ${inDays}d ago';
  }

  @override
  String get addHubAquaDropsHub => 'Aqua Drops Hub';

  @override
  String get addHubReady => 'Ready';

  @override
  String get defaultHubName => 'My Tank';

  @override
  String get addHubNotSigned => 'Not signed in.';

  @override
  String get addHubDeviceNoLongerExists => 'Device no longer exists.';

  @override
  String get addHubHubWasJustClaimed =>
      'This hub was just claimed by another user. Please search again.';

  @override
  String get addHubClaimHub => 'Claim this hub';

  @override
  String get addHubDeviceName => 'Device Name';

  @override
  String get addHubEGRooftopTank => 'e.g. Rooftop Tank';

  @override
  String get addHubDeviceNameRequired => 'Device name is required';

  @override
  String get addHubLocationOptional => 'Location (optional)';

  @override
  String get addHubEGBuilding3rd => 'e.g. Building A, 3rd Floor';

  @override
  String get addHubClaimButton => 'Claim Hub';

  @override
  String get addHubPhoneConnectThatHotspot =>
      'On your phone, connect to that hotspot (password Aquadrops@123). The setup page opens by itself (or open http://192.168.4.1 in your browser).';

  @override
  String get addHubPickHomeWiFi =>
      'Pick your home Wi-Fi, enter its password and tap Save.';

  @override
  String get addHubNote6CharacterDevice =>
      'Note the 6-character device code shown on the setup page.';

  @override
  String get addHubReconnectPhoneHomeWi =>
      'Reconnect your phone to your home Wi-Fi or mobile data, wait about a minute, then enter the device code here and tap Find.';

  @override
  String get addHubIfHotspotComesBack =>
      'If the hotspot comes back, the password was wrong · connect to it again and re-enter it. Hold the hub\'s BOOT button for 10 seconds to start Wi-Fi setup over.';

  @override
  String get addHubSetUpNewHub => 'Set up a new hub';

  @override
  String get addHubNewHubConnectWi => 'New hub? Connect it to Wi-Fi first';

  @override
  String get homeOpenWell => 'Open Well';

  @override
  String get homeUgTank => 'UG Tank';

  @override
  String get homeBorewell => 'Borewell';

  @override
  String get homeRiver => 'River';

  @override
  String get homeMunicipal => 'Municipal';

  @override
  String get homeOverheadTank => 'Overhead Tank';

  @override
  String get homeRainwater => 'Rainwater';

  @override
  String get homeCustom => 'Custom';

  @override
  String get homeNoDeviceAssigned => 'No device assigned';

  @override
  String get homeContactAdministrator => 'Contact your administrator.';

  @override
  String get homeWaitingFirstReading => 'Waiting for first reading…';

  @override
  String get homeHubWillConnectOnce => 'Hub will connect once powered on.';

  @override
  String get homeHub => 'Hub';

  @override
  String homeNodeSignal(String nodeSignal) {
    return 'Node signal: $nodeSignal';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navSettings => 'Settings';

  @override
  String get homeWaterSystemHeader => 'WATER SYSTEM';

  @override
  String get homeLastKnownLevelHub => 'Last known level · hub offline';

  @override
  String get homeSubmersiblePumpHeader => 'SUBMERSIBLE PUMP';

  @override
  String get homeMotorPumpHeader => 'MOTOR / PUMP';

  @override
  String get homeRunning => 'Running';

  @override
  String get homeWaterSource => 'Water Source';

  @override
  String get homeLevelMonitoringOff => 'Level monitoring off';

  @override
  String get homeMyHub => 'My Hub';

  @override
  String get homeIdle => 'Idle';

  @override
  String get homeStarting => 'Starting…';

  @override
  String get homeStopping => 'Stopping…';

  @override
  String get homeCooldown => 'Cooldown';

  @override
  String get homeFault => 'Fault';

  @override
  String get homeStandby => 'Standby';

  @override
  String get homeNoNode => 'No node';

  @override
  String get homeFloatFault => 'Float fault';

  @override
  String get homeOverheadTankHeader => 'OVERHEAD TANK';

  @override
  String get homeUgTankHeader => 'UG TANK';

  @override
  String homeFloatsState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'ok': 'Floats OK',
      'wrong': 'Floats wrong',
      'other': 'Floats: no data',
    });
    return '$_temp0';
  }

  @override
  String get ok => 'OK';

  @override
  String get homeMotorStart => 'Motor Start';

  @override
  String get homeMotorStop => 'Motor Stop';

  @override
  String get homeReturnAuto => 'Return to Auto';

  @override
  String get homeClearFault => 'Clear Fault';

  @override
  String get homeCoolingDown => 'cooling down';

  @override
  String get homeMotorFault => 'motor fault';

  @override
  String get homeMotorStopping => 'motor is stopping';

  @override
  String homeCmdSending(String command) {
    return '$command · Sending…';
  }

  @override
  String get homeCommandFailedSend => 'Command failed to send';

  @override
  String homeCmdPending(String command) {
    return '$command · Pending…';
  }

  @override
  String homeCmdDone(String command) {
    return '$command · Done';
  }

  @override
  String homeCmdFailed(String command, String reason) {
    return '$command · Failed$reason';
  }

  @override
  String homeCmdExpired(String command) {
    return '$command · Expired (hub offline?)';
  }

  @override
  String get homeMotorWaterTodayHeader => 'WATER TODAY';

  @override
  String get homeMotorLast24H => 'Last 24 h';

  @override
  String get homeMotorFilled => 'Filled';

  @override
  String get homeMotorUsed => 'Used';

  @override
  String get homeMotorLevelRange => 'Level range';

  @override
  String homeMotorWaterEstimate(String cap) {
    return 'Logic-based consumption estimate from the tank level sensors · tank size $cap L';
  }

  @override
  String get homeMotorWaterEstimateNoSize =>
      'Logic-based consumption estimate from the tank level sensors · set the tank size in Settings for litres';

  @override
  String get homeMotorMotorResting => 'Motor is resting';

  @override
  String get homeMotorAfterEveryRunMotor =>
      'After every run the motor takes a short rest. This protects it from overheating and from starting again and again.';

  @override
  String get homeMotorMotorStarting => 'Motor is starting';

  @override
  String get homeMotorWaitingMotorDrawCurrent =>
      'Waiting for the motor to draw current. This takes a few seconds.';

  @override
  String get homeMotorMotorStopping => 'Motor is stopping';

  @override
  String get homeMotorWillRestShortTime =>
      'It will rest for a short time before it can start again.';

  @override
  String get homeMotorMotorFault => 'Motor fault';

  @override
  String get homeMotorHubStoppedMotorKeep =>
      'The hub stopped the motor to keep it safe. Check the motor and wiring, then clear the fault.';

  @override
  String get homeMotorClearFault => 'Clear Fault';

  @override
  String get homeMotorReadyStartAgainShortly => 'Ready to start again shortly';

  @override
  String homeMotorReadyIn(String time) {
    return 'Ready to start in $time';
  }

  @override
  String get homeMotorScanningTankNodes => 'Scanning for tank nodes…';

  @override
  String homeMotorScanFailed(String reason) {
    return 'Scan failed$reason';
  }

  @override
  String get homeMotorNodePaired => 'Node paired';

  @override
  String homeMotorPairingFailed(String reason) {
    return 'Pairing failed$reason';
  }

  @override
  String get hubDidNotAnswer => 'The hub did not answer. Is it online?';

  @override
  String couldNotSend(String error) {
    return 'Could not send: $error';
  }

  @override
  String get nodeTankNodeHeader => 'TANK NODE';

  @override
  String get nodeTankNodePaired => 'Tank node paired';

  @override
  String get nodeNoTankNodePaired => 'No tank node paired yet';

  @override
  String get nodeNodeStatusUnknown => 'Node status unknown';

  @override
  String get nodeScanNewNode => 'Scan for a new node';

  @override
  String get nodeScanNodes => 'Scan for nodes';

  @override
  String get nodeHubMustOnlineScan => 'The hub must be online to scan.';

  @override
  String get nodeScanningAbout30S =>
      'Scanning (about 30 s). Power on the tank node now.';

  @override
  String get nodeNodesFound => 'Nodes found';

  @override
  String get nodeReplaceTankNode => 'Replace tank node?';

  @override
  String nodeReplaceConfirmBody(String oldId, String newId) {
    return 'Replace node $oldId with $newId? The old node will stop reporting.';
  }

  @override
  String get nodeCurrentlyPaired => 'currently paired';

  @override
  String get nodeReplace => 'Replace';

  @override
  String nodeIdLabel(String nodeId) {
    return 'Node $nodeId';
  }

  @override
  String get nodeSignalUnknown => 'Signal unknown';

  @override
  String nodeSignalDbm(String rssi) {
    return 'Signal $rssi dBm';
  }

  @override
  String get nodePair => 'Pair';

  @override
  String get nodeGood => 'Good';

  @override
  String get nodeWeak => 'Weak';

  @override
  String get nodeNoSignal => 'No signal';

  @override
  String nodeSnr(String snr) {
    return 'SNR $snr dB';
  }

  @override
  String get nodeTankNodeSignalHeader => 'TANK NODE SIGNAL';

  @override
  String get homeMotorMotorIdle => 'Motor idle';

  @override
  String get homeMotorStarting => 'Starting…';

  @override
  String get homeMotorMotorRunning => 'Motor running';

  @override
  String get homeMotorStoppingShort => 'Stopping…';

  @override
  String get homeMotorRestingState => 'Motor resting';

  @override
  String get homeMotorMotorControlOffSettings =>
      'Motor control is off in Settings';

  @override
  String get hubIsOffline => 'Hub is offline';

  @override
  String get homeMotorAutoModeLevelBased => 'Auto mode · level-based control';

  @override
  String get homeMotorStoppingPleaseWait => 'Stopping · please wait';

  @override
  String get homeMotorRestingReadyStartSoon => 'Resting · ready to start soon';

  @override
  String get homeMotorFaultSeeMessageBelow => 'Fault · see the message below';

  @override
  String get homeMotorWaitingCurrentSensor => 'Waiting for the current sensor';

  @override
  String get homeMotorHighCurrentMotorOverloaded =>
      'High current · motor is overloaded';

  @override
  String get homeMotorMotorRunningNormally => 'Motor is running normally';

  @override
  String homeMotorRunningFor(String duration) {
    return 'Running normally · $duration';
  }

  @override
  String fillWaterReached(String duration) {
    return 'Water reached the tank in $duration';
  }

  @override
  String fillFilling(String duration) {
    return 'Filling for $duration';
  }

  @override
  String fillTimeLeft(String minutes) {
    return 'About $minutes min left';
  }

  @override
  String historyWaterIn(String duration) {
    return 'Water in $duration';
  }

  @override
  String historyFillFor(String duration) {
    return 'Filling $duration';
  }

  @override
  String get homeMotorMotorOffNoCurrent => 'Motor is off · no current';

  @override
  String get homeMotorLowCurrent => 'Low current';

  @override
  String get homeMotorCurrent3PhaseHeader => 'CURRENT · 3 PHASE';

  @override
  String get homeMotorMotorCurrentHeader => 'MOTOR CURRENT';

  @override
  String homeMotorSafeLimitBelow(String ctOverloadThresholdAmps) {
    return '  ·  Safe limit below $ctOverloadThresholdAmps A';
  }

  @override
  String get homeMotorOffButton => 'OFF';

  @override
  String get homeMotorOnButton => 'ON';

  @override
  String get homeMotorStopMotor => 'Stop the motor?';

  @override
  String get homeMotorStartMotor => 'Start the motor?';

  @override
  String get homeMotorMotorWillSwitchedOff =>
      'The motor will be switched off now.';

  @override
  String get homeMotorMakeSureSourceHas =>
      'Make sure the source has water. The motor will be switched on now.';

  @override
  String get homeMotorMotorLast24HHeader => 'MOTOR · LAST 24 H';

  @override
  String get homeMotorLoading => 'Loading…';

  @override
  String homeMotorRunsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs',
      one: '1 run',
    );
    return '$_temp0';
  }

  @override
  String get homeMotorPeakCurrentHeader => 'PEAK CURRENT';

  @override
  String homeMotorLimit(String ctOverloadThresholdAmps) {
    return 'Limit $ctOverloadThresholdAmps A';
  }

  @override
  String get homeMotorAuto => '⚡ Auto';

  @override
  String get homeMotorManual => '✋ Manual';

  @override
  String get homeMotorDataMayOutdated => 'Data may be outdated';

  @override
  String get homeMotorDeviceOfflineShowingLast =>
      'Device offline · showing last reading';

  @override
  String get settingsAppearanceThemeLightDark =>
      'appearance theme light dark mode system display colour color night';

  @override
  String get settingsWaterSourceTypeBorewell =>
      'water source type borewell well municipal supply tanker custom name';

  @override
  String get settingsOverheadTankOhtTop =>
      'overhead tank oht top tank size volume capacity litres liters float floats level levels percent threshold motor start stop minimum maximum';

  @override
  String get settingsUndergroundTankUgSump =>
      'underground tank ug sump size volume capacity litres liters float floats top middle bottom level monitoring';

  @override
  String get settingsOperatingModeAutoAutomatic =>
      'operating mode auto automatic manual status only local control';

  @override
  String get settingsMotorSettingsProtectionControl =>
      'motor settings protection control enabled lock cooldown rest max run time level not rising no rise inlet no water check wait grace start motor type phase single three pump';

  @override
  String get settingsTankNodeScanPair =>
      'tank node scan pair paired sensor link check signal radio noise strength rssi snr quality replace offline';

  @override
  String get settingsHubFirmwareUpdateUpgrade =>
      'hub firmware update upgrade ota version install';

  @override
  String get settingsAlertAlertsRulesNotification =>
      'alert alerts rules notification notifications phone push test low level overload current amps offline tank node beep buzzer sound siren';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsWaterSource => 'Water Source';

  @override
  String get settingsOverheadTank => 'Overhead Tank';

  @override
  String get settingsUndergroundTank => 'Underground Tank';

  @override
  String get settingsOperatingMode => 'Operating Mode';

  @override
  String get settingsMotorSettings => 'Motor Settings';

  @override
  String get settingsTankNode => 'Tank Node';

  @override
  String get settingsHubFirmware => 'Hub Firmware';

  @override
  String get settingsAlertRules => 'Alert Rules';

  @override
  String get settingsUnsavedChanges => 'Unsaved changes';

  @override
  String get settingsSomeSettingsWereChanged =>
      'Some settings were changed but not saved. What would you like to do?';

  @override
  String get settingsStay => 'Stay';

  @override
  String get discard => 'Discard';

  @override
  String get settingsSaveAll => 'Save all';

  @override
  String get settingsOverheadTankCapacityMust =>
      'Overhead tank capacity must be greater than 0';

  @override
  String get settingsEnterCustomSourceName => 'Enter a custom source name';

  @override
  String get settingsUgLevelsBottomMiddle =>
      'UG levels: bottom < middle < 100 (e.g. 20 / 50 / 100)';

  @override
  String settingsMotorOverloadMustBetween(
    String overloadMinAmps,
    String overloadMaxAmps,
  ) {
    return 'Motor overload must be between $overloadMinAmps and $overloadMaxAmps A';
  }

  @override
  String get settingsMotorLevelMustBelow =>
      'Motor ON level must be below the motor OFF level';

  @override
  String settingsSaveFailed(String message) {
    return 'Save failed: $message';
  }

  @override
  String get settingsSaving => 'Saving…';

  @override
  String get settingsAllChangesSaved => 'All changes saved';

  @override
  String get settingsYouHaveUnsavedChanges => 'You have unsaved changes';

  @override
  String get settingsNoChanges => 'No changes';

  @override
  String settingsLastSavedTodayAt(String last) {
    return 'Last saved today at $last';
  }

  @override
  String get settingsRecommended => 'Recommended';

  @override
  String get settingsSavingButton => 'Saving';

  @override
  String get settingsSaved => 'Saved';

  @override
  String get settingsSave => 'Save';

  @override
  String get settingsTanksWaterSource => 'Tanks and water source';

  @override
  String get settingsMotorControl => 'Motor and control';

  @override
  String get settingsAlertsNotifications => 'Alerts and notifications';

  @override
  String get settingsTankNodeLink => 'Tank node and link';

  @override
  String get settingsHubApp => 'Hub and app';

  @override
  String settingsSummaryGround(String ugTankCapacityLitres) {
    return ' · Ground $ugTankCapacityLitres L';
  }

  @override
  String settingsSummaryTanks(String source, String roofLitres, String ground) {
    return '$source · Roof $roofLitres L$ground';
  }

  @override
  String settingsAutoStartsAtStops(
    String minLevelPercent,
    String maxLevelPercent,
  ) {
    return 'Auto · starts at $minLevelPercent%, stops at $maxLevelPercent%';
  }

  @override
  String get settingsManualYouUseOff =>
      'Manual · you use the ON and OFF buttons';

  @override
  String get settingsStatusOnlyNoMotor => 'Status only · no motor control';

  @override
  String settingsLowLevelOverloadOffline(
    String alertLowLevelPct,
    String alertMotorOverloadAmps,
    String alertOfflineMinutes,
  ) {
    return 'Low level $alertLowLevelPct% · overload $alertMotorOverloadAmps A · offline $alertOfflineMinutes min';
  }

  @override
  String get settingsPairedRunLinkCheck => 'Paired · run a link check here';

  @override
  String get settingsNotPairedYetScan => 'Not paired yet · scan and pair';

  @override
  String get settingsLightDarkFollowPhone => 'Light, dark or follow phone';

  @override
  String settingsOhtSummary(String capacityLitres) {
    return '$capacityLitres L · float levels and motor logic';
  }

  @override
  String get settingsMonitoring3Floats => 'Monitoring on · 3 floats';

  @override
  String get settingsMonitoringOff => 'Monitoring off';

  @override
  String get modeStatusOnly => 'Status only';

  @override
  String get settingsControlProtectionMotorType =>
      'Control, protection and motor type';

  @override
  String get settingsScanPairCheckTank =>
      'Scan, pair and check the tank node link';

  @override
  String get settingsWhatYouGetNotified => 'What you get notified about';

  @override
  String get settingsSaveDiscardChangesMotor =>
      'Save or discard your changes in Motor and control first';

  @override
  String settingsCouldNotSave(String message) {
    return 'Could not save: $message';
  }

  @override
  String get settingsQuickSettingsHeader => 'QUICK SETTINGS';

  @override
  String get settingsMotorControlOffChange =>
      'Motor control is off. Change it under Motor and control.';

  @override
  String get settingsAutoMode => 'Auto mode';

  @override
  String get settingsSystemRunsMotorBy =>
      'The system runs the motor by tank level';

  @override
  String get settingsYouRunMotorWith =>
      'You run the motor with the ON and OFF buttons';

  @override
  String get settingsSwitchAutoMode => 'Switch to Auto mode?';

  @override
  String get settingsSwitchManualMode => 'Switch to Manual mode?';

  @override
  String get settingsSystemWillStartStop =>
      'The system will start and stop the motor by itself, based on the tank level.';

  @override
  String get settingsAutomaticControlStopsYou =>
      'Automatic control stops. You will use the ON and OFF buttons.';

  @override
  String get settingsQuickMotorControl => 'Motor control';

  @override
  String get settingsTurnOffLockAll => 'Turn off to lock all motor commands';

  @override
  String get settingsLockMotorControl => 'Lock motor control?';

  @override
  String get settingsMotorCannotStartedStopped =>
      'The motor cannot be started or stopped from the app until you turn this back on.';

  @override
  String get settingsBeepWhenTankNode => 'Beep when tank node is offline';

  @override
  String get settingsMotorFaultBeepsAlways =>
      'Motor fault beeps always stay on';

  @override
  String couldNotSave(String error) {
    return 'Could not save: $error';
  }

  @override
  String get settingsBack => 'Back';

  @override
  String get settingsSearchSettings => 'Search settings';

  @override
  String get settingsNoSettingsMatchSearch => 'No settings match your search';

  @override
  String get signOutCapital => 'Sign Out';

  @override
  String get settingsVersionUpdates => 'Version and updates';

  @override
  String settingsUpdating(String otaProgress) {
    return 'Updating… $otaProgress%';
  }

  @override
  String settingsFirmwareUpdateAvailable(
    String firmwareVersion,
    String version,
  ) {
    return 'v$firmwareVersion · Update available v$version';
  }

  @override
  String settingsFirmwareNoUpdatesYet(String firmwareVersion) {
    return 'v$firmwareVersion · No updates yet';
  }

  @override
  String settingsFirmwareUpToDate(String firmwareVersion) {
    return 'v$firmwareVersion · Up to date';
  }

  @override
  String get settingsWaterSourceHeader => 'WATER SOURCE';

  @override
  String get settingsWaterSourceType => 'Water Source Type';

  @override
  String get settingsUndergroundTankSSize =>
      'The underground tank’s size and float levels are set in the Underground Tank menu. The overhead tank size is in the Overhead Tank menu.';

  @override
  String get settingsSaveThenUndergroundTank =>
      'Save this, then an Underground Tank menu appears for its size and float levels.';

  @override
  String get settingsUndergroundTankMonitoringOnly =>
      'Underground tank monitoring is only for the UG Tank source. It switches off when you save another source.';

  @override
  String get settingsCustomSourceName => 'Custom source name';

  @override
  String get settingsEGRiverPump => 'e.g. River pump, Roof tank…';

  @override
  String get settingsOverheadTankSizeHeader => 'OVERHEAD TANK SIZE';

  @override
  String get settingsOverheadTankCapacity => 'Overhead Tank Capacity';

  @override
  String get settingsOhtFullHint => 'Overhead tank full (100%)';

  @override
  String get settingsMotorOnThreshold => 'Motor ON threshold';

  @override
  String get settingsMotorOffThreshold => 'Motor OFF threshold';

  @override
  String get settingsUndergroundTankHeader => 'UNDERGROUND TANK';

  @override
  String get settingsEnableUgTankMonitoring => 'Enable UG tank monitoring';

  @override
  String get settingsUgFloatsNote =>
      'UG tank uses 3 float switches wired to the hub (bottom → top). Empty UG stops the motor.';

  @override
  String get settingsUndergroundTankCapacity => 'Underground Tank Capacity';

  @override
  String get settingsUgLevelSteps => 'UG level steps (3 floats)';

  @override
  String get settingsBottomFloat => 'Bottom float';

  @override
  String get settingsMiddleFloat => 'Middle float';

  @override
  String get settingsTopFloat => 'Top float';

  @override
  String get settingsUgLevelHeader => 'UG LEVEL';

  @override
  String get settingsNoReading => 'No reading';

  @override
  String get settingsUgVolumeHeader => 'UG VOLUME';

  @override
  String settingsUgVolumeOf(String cap) {
    return 'of $cap L';
  }

  @override
  String get settingsLevelConfigurationHeader => 'LEVEL CONFIGURATION';

  @override
  String get settings3Level => '3-Level';

  @override
  String get settings4Level => '4-Level';

  @override
  String settingsFloatNeverWet(String float) {
    return 'Float $float has never been wet. If the tank has been full since pairing, check its wiring.';
  }

  @override
  String get settingsMotorThresholdsHeader => 'MOTOR THRESHOLDS';

  @override
  String get settingsMotorStartsWhenLevel =>
      'Motor starts when level falls to:';

  @override
  String get settingsMotorStopsWhenLevel => 'Motor stops when level reaches:';

  @override
  String get settingsOperatingModeHeader => 'OPERATING MODE';

  @override
  String get settingsAuto => '⚡  Auto';

  @override
  String get settingsHubControlsMotorAutomatically =>
      'Hub controls motor automatically based on level thresholds';

  @override
  String get settingsManual => '✋  Manual';

  @override
  String get settingsControlMotorManuallyFrom =>
      'Control the motor manually from the app';

  @override
  String get settingsStatusOnly => '👁️  Status only';

  @override
  String get settingsMonitorWaterLevelOnly =>
      'Monitor water level only · no motor control';

  @override
  String get settingsMotorSettingsHeader => 'MOTOR SETTINGS';

  @override
  String get settingsMotorControlEnabled => 'Motor control enabled';

  @override
  String get settingsDisableLockOutAll =>
      'Disable to lock out all motor commands';

  @override
  String get settingsHubButtonNote =>
      'Hub button: hold for 3 seconds to start / stop the motor (manual mode).';

  @override
  String get settingsCooldownPeriod => 'Cooldown period';

  @override
  String get settingsMotorRestsLongAfter =>
      'The motor rests this long after every run, in Auto and Manual. After a power cut it also waits at least 3 minutes before starting.';

  @override
  String get settingsMaxRunTime => 'Max run time';

  @override
  String get settingsMotorStopsWithFault =>
      'The motor stops with a fault if it runs longer than this.';

  @override
  String get settingsLevelNotRisingAutomatic => 'Level not rising: automatic';

  @override
  String get settingsHubLearnsNormalFill =>
      'The hub learns the normal fill speed';

  @override
  String get settingsFaultIfOneLevel =>
      'Fault if one level step takes longer than the time below';

  @override
  String get settingsNoRiseTime => 'No-rise time';

  @override
  String get settingsInletNoWaterCheck => 'Inlet no-water check';

  @override
  String get settingsStopMotorIfNo =>
      'Stop the motor if no water reaches the tank inlet';

  @override
  String get settingsWaitTime => 'Wait time';

  @override
  String get settingsHowLongWaterMay =>
      'How long water may take to reach the inlet after the motor starts (longer pipe = longer wait).';

  @override
  String get settingsStartGrace => 'Start grace';

  @override
  String get settingsElectricianSettingDuringFirst =>
      'Electrician setting. During the first seconds of a run the overload alarm only trips at 3× the overload value (motor start current). Leave at 5 s unless your electrician says otherwise.';

  @override
  String get settingsMotorTypeHeader => 'MOTOR TYPE';

  @override
  String get settingsSinglePhase => 'Single phase';

  @override
  String get settingsThreePhase => 'Three phase';

  @override
  String get settings1CtSensor => '1 CT sensor';

  @override
  String get settings3CtSensors => '3 CT sensors';

  @override
  String get settingsMotorCurrentReadFrom =>
      'Motor current is read from CT 1 only.';

  @override
  String get settingsClampOneCtEach =>
      'Clamp one CT on each phase (L1, L2, L3). The app shows all three currents and the motor stops on phase loss or imbalance.';

  @override
  String get settingsAlertRulesHeader => 'ALERT RULES';

  @override
  String get settingsLowLevelAlert => 'Low Level Alert (%)';

  @override
  String get settingsSendAlertWhenLevel =>
      'Send alert when level drops below this %';

  @override
  String get settingsMotorOverload => 'Motor Overload (A)';

  @override
  String get settingsAlertWhenMotorCurrent =>
      'Alert when motor current exceeds this (0.5–200 A)';

  @override
  String get settingsOfflineAlertMinutes => 'Offline Alert (minutes)';

  @override
  String get settingsSendAlertWhenHub =>
      'Send alert when hub is silent for this many minutes';

  @override
  String get settingsAlertStillShowsApp =>
      'The alert still shows in the app. Motor fault beeps always stay on. Changes right away.';

  @override
  String get settingsLevelMarkersPreview => 'Level markers preview';

  @override
  String settingsMotorOnAt(String minLevel) {
    return 'Motor ON at $minLevel%';
  }

  @override
  String settingsMotorOffAt(String maxLevel) {
    return 'Motor OFF at $maxLevel%';
  }

  @override
  String settingsMotorRunsBetween(String minLevel, String maxLevel) {
    return 'Motor runs between $minLevel%–$maxLevel%';
  }

  @override
  String get firmwareWaitingHub => 'Waiting for the hub…';

  @override
  String get firmwareFirmwareVersionUnknown => 'Firmware version unknown';

  @override
  String firmwareVersionLabel(String current) {
    return 'Firmware v$current';
  }

  @override
  String get firmwareUpToDate => 'Up to date';

  @override
  String get firmwareNoUpdateAvailableRight =>
      'No update available right now. When a new hub firmware is released, it will show up here.';

  @override
  String get firmwareMotorRunningStopFirst =>
      'Motor is running · stop it first';

  @override
  String firmwareUpdateAvailable(String version) {
    return 'Update available · v$version';
  }

  @override
  String get firmwareStarting => 'Starting…';

  @override
  String firmwareUpdateToButton(String version) {
    return 'Update to v$version';
  }

  @override
  String get firmwareDownloading => 'Downloading';

  @override
  String get firmwareInstalling => 'Installing';

  @override
  String get firmwareRestarting => 'Restarting';

  @override
  String get firmwareChecking => 'Checking';

  @override
  String get firmwareUpdatingHub => 'Updating the hub…';

  @override
  String firmwareUpdatingTo(String otaTargetVersion) {
    return 'Updating to v$otaTargetVersion…';
  }

  @override
  String get firmwarePleaseWait => 'Please wait…';

  @override
  String get firmwareKeepHubPoweredMotor =>
      'Keep the hub powered. The motor is locked during the update.';

  @override
  String firmwareUpdatedTo(String otaTargetVersion) {
    return 'Updated to v$otaTargetVersion';
  }

  @override
  String get firmwareUpdateFailedOldFirmware =>
      'Update failed · the old firmware is still running';

  @override
  String get firmwareUpdateRolledBackPrevious =>
      'Update rolled back · the previous firmware is running again';

  @override
  String get firmwareHubCouldNotStart => 'The hub could not start the update';

  @override
  String firmwareUpdateConfirmTitle(String version) {
    return 'Update hub to v$version?';
  }

  @override
  String get firmwareHubWillDownloadInstall =>
      'The hub will download and install the update, then restart. It takes a few minutes. Keep the hub powered, and the motor cannot be used meanwhile.';

  @override
  String get firmwareYesUpdate => 'Yes, update';

  @override
  String get linkCheckHubCouldNotStart => 'The hub could not start the check.';

  @override
  String linkCheckStartFailedOldFirmware(String reason) {
    return 'The hub could not start the check: $reason. Update the hub firmware (2.6.2 or newer) in Settings, Hub Firmware.';
  }

  @override
  String linkCheckStartFailedReason(String reason) {
    return 'The hub could not start the check: $reason';
  }

  @override
  String linkCheckHeadlineHeard(String heard) {
    return '$heard heard';
  }

  @override
  String linkCheckHeadlineOf(String heard, String expected) {
    return '$heard of $expected';
  }

  @override
  String get linkCheckCaption => 'of messages arrived';

  @override
  String linkCheckCaptionShortOver(String expected) {
    return 'messages, $expected expected';
  }

  @override
  String linkCheckCaptionOver(String heard, String expected) {
    return 'of messages arrived ($heard heard, $expected expected)';
  }

  @override
  String get linkCheckCaptionShort => 'messages arrived';

  @override
  String linkCheckCaptionCounts(String heard, String expected) {
    return 'of messages arrived ($heard of $expected)';
  }

  @override
  String get linkCheckExcellentLink => 'Excellent link';

  @override
  String get linkCheckGoodLink => 'Good link';

  @override
  String get linkCheckMarginalLink => 'Marginal link';

  @override
  String get linkCheckPoorLink => 'Poor link';

  @override
  String get linkCheckNodeNotHeard => 'Node not heard';

  @override
  String get linkCheckWasQuickCheckRun =>
      ' This was a quick check. Run it again to be sure.';

  @override
  String get linkCheckAirNoisyHereKeep =>
      ' The air is noisy here. Keep the hub and node away from routers, inverters and motors.';

  @override
  String get linkCheckLinkStrongNothingDo =>
      'The link is strong. Nothing to do.';

  @override
  String linkCheckLinkHealthy(String extra, String quick) {
    return 'The link is healthy.$extra$quick';
  }

  @override
  String linkCheckLinkWorksButLoses(String extra, String quick) {
    return 'The link works but loses some messages. Raise the node antenna or move the hub nearer to a window.$extra$quick';
  }

  @override
  String linkCheckManyMessagesAreBeing(String extra) {
    return 'Many messages are being lost. Move the hub or the node closer, and keep the antennas upright and clear of metal.$extra';
  }

  @override
  String get linkCheckHubHeardNothingFrom =>
      'The hub heard nothing from the node. Check the node has power and is paired, then run the check again.';

  @override
  String get linkCheckLinkCheckHeader => 'LINK CHECK';

  @override
  String get linkCheckTestRadioLinkBetween =>
      'Test the radio link between the hub and the tank node. It takes under a minute and does not affect the motor.';

  @override
  String get linkCheckRunAgain => 'Run again';

  @override
  String get linkCheckRunLinkCheck => 'Run link check';

  @override
  String get linkCheckHubMustOnlineRun =>
      'The hub must be online to run the check.';

  @override
  String get linkCheckLastCheckDidNot =>
      'The last check did not finish. Run it again.';

  @override
  String get linkCheckHubCouldNotRun =>
      'The hub could not run the check right now. Try again in a minute.';

  @override
  String linkCheckRunFailedReason(String reason) {
    return 'The hub could not run the check: $reason';
  }

  @override
  String linkCheckListeningNodeSLeft(int left) {
    return 'Listening to the node, $left s left. Keep the node powered and in place.';
  }

  @override
  String get linkCheckFinishingUp => 'Finishing up…';

  @override
  String get linkCheckSignalStrength => 'Signal strength';

  @override
  String linkCheckRssiRange(String rssiMin, String rssiMax) {
    return '($rssiMin to $rssiMax)';
  }

  @override
  String get linkCheckSignalQuality => 'Signal quality';

  @override
  String get linkCheckBackgroundNoise => 'Background noise';

  @override
  String get linkCheckGarbledMessages => 'Garbled messages';

  @override
  String get linkCheckNodeSignalOverTime => 'Node signal over time';

  @override
  String get linkCheckCouldNotLoadSignal =>
      'Could not load the signal history.';

  @override
  String get linkCheckNotEnoughReadingsYet =>
      'Not enough readings yet. The line appears after the hub has been running firmware 2.6.2 for a while.';

  @override
  String get linkCheck24HAgo => '24 h ago';

  @override
  String linkCheckHoursAgo(String hours) {
    return '$hours h ago';
  }

  @override
  String linkCheckTodayAt(String time) {
    return 'Today $time';
  }

  @override
  String get linkCheckGood => 'Good';

  @override
  String get linkCheckWeak => 'Weak';

  @override
  String get motorHealthHealthy => 'Healthy';

  @override
  String get motorHealthKeepEye => 'Keep an eye on it';

  @override
  String get motorHealthServiceSoon => 'Service soon';

  @override
  String get motorHealthLearningMotor => 'Learning your motor';

  @override
  String get motorHealthRelearnNormalCurrent => 'Relearn normal current?';

  @override
  String get motorHealthUseAfterMotorPump =>
      'Use this after the motor or pump was repaired or replaced. The hub forgets what it learned and learns the normal current again over the next few runs. Motor health shows \"Learning\" until then.';

  @override
  String get motorHealthRelearn => 'Relearn';

  @override
  String get motorHealthSentHubWillRelearn =>
      'Sent. The hub will relearn over the next runs.';

  @override
  String get motorHealthMotorHealthHeader => 'MOTOR HEALTH';

  @override
  String motorHealthLearned3GoodRuns(String baselineRunsLearned) {
    return 'Learned $baselineRunsLearned of 3 good runs. Health appears after a few normal runs.';
  }

  @override
  String get motorHealthMotorCurrentLooksNormal =>
      'Motor current looks normal.';

  @override
  String get motorHealthRunningCurrentVsNormal => 'Running current vs normal';

  @override
  String motorHealthNormalMotor(String baselineAmps) {
    return 'Normal for this motor: $baselineAmps A';
  }

  @override
  String get motorHealthPhaseBalance => 'Phase balance';

  @override
  String motorHealthOff(String imb) {
    return '$imb% off';
  }

  @override
  String get motorHealthUnder10GoodOver =>
      'Under 10% is good. Over 20% needs a check.';

  @override
  String get motorHealthRelearnButton => 'Relearn normal current';

  @override
  String get notifCriticalLowWater => 'Critical low water';

  @override
  String get notifTankAlmostEmpty => 'Tank is almost empty';

  @override
  String get notifUndergroundTankEmpty => 'Underground tank empty';

  @override
  String get notifNothingLeftPump => 'Nothing left to pump';

  @override
  String get notifHubOffline => 'Hub offline';

  @override
  String get notifHubStoppedReporting => 'Hub stopped reporting';

  @override
  String get notifMotorOverload => 'Motor overload';

  @override
  String get notifMotorDrawingTooMuch => 'Motor drawing too much current';

  @override
  String get notifMotorFault => 'Motor fault';

  @override
  String get notifMotorStoppedBecauseFault =>
      'Motor stopped because of a fault';

  @override
  String get notifRunningWithRelayOff => 'Running with relay off';

  @override
  String get notifMotorStartedAtStarter => 'Motor started at the starter';

  @override
  String get notifDryRun => 'Dry run';

  @override
  String get notifMotorRunningWithoutWater => 'Motor running without water';

  @override
  String get notifPhaseLost => 'Phase lost';

  @override
  String get notifOnePhaseMissingMotor => 'One phase missing, motor stopped';

  @override
  String get notifCurrentImbalance => 'Current imbalance';

  @override
  String get notifPhasesAreNotSharing => 'Phases are not sharing the load';

  @override
  String get notifRunningCurrentRising => 'Running current rising';

  @override
  String get notifPumpBearingsMayNeed => 'Pump or bearings may need service';

  @override
  String get notifStartingTooOften => 'Starting too often';

  @override
  String get notifMotorCyclingOff => 'Motor is cycling on and off';

  @override
  String get notifTestSentShouldArrive =>
      'Test sent. It should arrive in a few seconds.';

  @override
  String get notifPhoneNotificationsHeader => 'PHONE NOTIFICATIONS';

  @override
  String get notifAlertsOnlyNormalActivity =>
      'Alerts only. Normal activity like motor start or stop never sends a notification. These switches are for your account and save instantly.';

  @override
  String get notifSendAlertsPhone => 'Send alerts to this phone';

  @override
  String get notifSendTestNotification => 'Send test notification';

  @override
  String tankArtStatusSensor(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'wet': 'Status Sensor (Wet)',
      'other': 'Status Sensor (Dry)',
    });
    return '$_temp0';
  }

  @override
  String get tankArtStatusSensorLabel => 'Status Sensor';

  @override
  String get tankArtWet => '(Wet)';

  @override
  String get tankArtDry => '(Dry)';

  @override
  String get levelWordEmpty => 'Empty';

  @override
  String get levelWordLow => 'Low';

  @override
  String get levelWordHalf => 'Half';

  @override
  String get levelWordGood => 'Good';

  @override
  String get levelWordHigh => 'High';

  @override
  String get levelWordFull => 'Full';

  @override
  String get levelStageEmpty => 'Empty';

  @override
  String get levelStageLow => 'Low';

  @override
  String get levelStageHalf => 'Half';

  @override
  String get levelStageHigh => 'High';

  @override
  String get levelStageFull => 'Full';

  @override
  String get appearanceHeader => 'APPEARANCE';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceFollowsPhoneSLight =>
      'Follows your phone’s light / dark setting.';

  @override
  String get appearanceSavedDeviceOnly => 'Saved on this device only.';

  @override
  String get language => 'Language';

  @override
  String get languageHeader => 'LANGUAGE';

  @override
  String get languageSavedOnAccount =>
      'Saved on your account and used on every phone you sign in on.';

  @override
  String get languageSubtitle => 'App language';

  @override
  String get homeCmdGeneric => 'Command';

  @override
  String get addHubPowerOnHub =>
      'Power on the hub. A new hub opens its own Wi-Fi hotspot named \"AquaDrops-XXXX\".';

  @override
  String durS(String s) {
    return '${s}s';
  }

  @override
  String durM(String m) {
    return '${m}m';
  }

  @override
  String durH(String h) {
    return '${h}h';
  }

  @override
  String durMS(String m, String s) {
    return '${m}m ${s}s';
  }

  @override
  String durHM(String h, String m) {
    return '${h}h ${m}m';
  }

  @override
  String get historyRange24h => '24 h';

  @override
  String get historyRange7d => '7 d';

  @override
  String get historyRange30d => '30 d';

  @override
  String get linkNoiseQuiet => 'quiet';

  @override
  String get linkNoiseNormal => 'normal';

  @override
  String get linkNoiseNoisy => 'noisy';

  @override
  String get linkCheckNow => 'now';

  @override
  String get hubLevelUnknown => 'unknown';

  @override
  String get hubLevelStale => 'not updating';

  @override
  String get hubLevelFault => 'faulty';

  @override
  String hubMsgAutoStart(String level) {
    return 'Motor started automatically at $level%';
  }

  @override
  String hubMsgRelayOff(String amps) {
    return 'Motor running but the hub relay is OFF ($amps A): contactor stuck or started at the starter. Switch it off at the starter.';
  }

  @override
  String hubMsgTankFull(String level) {
    return 'Tank full ($level%) · motor stopped';
  }

  @override
  String hubMsgLowWater(String level, String limit) {
    return 'Water level $level% (alert at $limit%)';
  }

  @override
  String hubMsgNodeSilent(String minutes) {
    return 'No signal from tank node for $minutes min';
  }

  @override
  String hubMsgLevelBadNearFull(String state) {
    return 'Tank level $state near full · motor stopped';
  }

  @override
  String hubMsgLevelBad2Min(String state) {
    return 'Tank level $state for 2 min · motor stopped';
  }

  @override
  String hubMsgShortCycle(String count) {
    return 'Motor started $count times in the last hour · check floats, leaks or the min/max levels';
  }

  @override
  String hubMsgImbalanceWarn(String percent) {
    return 'Phase currents unbalanced $percent% · check the supply voltage or the motor winding';
  }

  @override
  String hubMsgDrift(String percent) {
    return 'Running current rising ($percent% of normal), check pump or bearings';
  }

  @override
  String get hubMsgUgEmptyStopped => 'UG tank empty · motor stopped';

  @override
  String get hubMsgUgEmptyBlocked => 'UG tank empty · motor blocked';

  @override
  String hubMsgPhaseMissingStart(String phase) {
    return 'Phase missing at start (L$phase)';
  }

  @override
  String get hubMsgNoCurrent => 'No current after start';

  @override
  String hubMsgMaxRuntime(String minutes) {
    return 'Maximum run time of $minutes min reached';
  }

  @override
  String hubMsgOverload(String amps, String limit) {
    return 'Overload: $amps A, limit $limit A';
  }

  @override
  String get hubMsgCurrentLost => 'Current lost while running';

  @override
  String hubMsgPhaseLoss(String phase) {
    return 'Phase lost on L$phase';
  }

  @override
  String hubMsgPhaseImbalanceStop(String percent) {
    return 'Phase imbalance $percent%';
  }

  @override
  String hubMsgDryRunCurrent(String amps, String baseline) {
    return 'Dry run: $amps A, below 60% of $baseline A';
  }

  @override
  String hubMsgInletDry(String seconds) {
    return 'No water at inlet for $seconds s · dry run or motor not working';
  }

  @override
  String hubMsgNoRise(String minutes) {
    return 'Tank level not rising for $minutes min · check floats, valve, pipe or pump';
  }

  @override
  String notifTestFailedCode(String code) {
    return 'Could not send the test notification ($code).';
  }

  @override
  String get notifTestFailed => 'Could not send the test notification.';
}
