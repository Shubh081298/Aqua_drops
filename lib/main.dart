import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/auth/screens/account_status_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/registration_screen.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/super_admin/screens/super_admin_dashboard.dart';
import 'features/user/screens/owner_home_screen.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale_controller.dart';
import 'app_colors.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await NotificationService.init(messengerKey: _messengerKey);
  await ThemeController.instance.load();
  await LocaleController.instance.load();
  LocaleController.instance.startAccountSync();
  runApp(const _AuthResetRoot());
}

/// Gives every sign-in a clean slate. Data streams from the previous account
/// are cut off by the security rules the moment its user signs out; left in
/// place, they stay stuck on "permission-denied" and show that error to the
/// next account. When a signed-in user signs out, the whole provider scope is
/// rebuilt so the next account starts fresh (and sees none of the old data).
class _AuthResetRoot extends StatefulWidget {
  const _AuthResetRoot();
  @override
  State<_AuthResetRoot> createState() => _AuthResetRootState();
}

class _AuthResetRootState extends State<_AuthResetRoot> {
  int  _epoch    = 0;
  bool _hadUser  = FirebaseAuth.instance.currentUser != null;
  bool _afterSignOut = false;
  StreamSubscription<User?>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u == null && _hadUser && mounted) {
        setState(() { _epoch++; _afterSignOut = true; });
      }
      _hadUser = u != null;
    });
  }

  @override
  void dispose() { _sub?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => ProviderScope(
        key: ValueKey(_epoch),
        // After a sign-out go straight to the login screen (no splash).
        child: AquaDropsApp(initialRoute: _afterSignOut ? '/login' : '/'),
      );
}

class AquaDropsApp extends StatefulWidget {
  const AquaDropsApp({super.key, this.initialRoute = '/'});
  final String initialRoute;

  @override
  State<AquaDropsApp> createState() => _AquaDropsAppState();
}

class _AquaDropsAppState extends State<AquaDropsApp>
    with WidgetsBindingObserver {
  bool? _lastDark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.instance.addListener(_onThemeChanged);
    LocaleController.instance.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    ThemeController.instance.removeListener(_onThemeChanged);
    LocaleController.instance.removeListener(_onThemeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onThemeChanged() => setState(() {});

  // Phone switched between light and dark while the app uses "System".
  @override
  void didChangePlatformBrightness() {
    if (ThemeController.instance.setting == AppThemeSetting.system) {
      setState(() {});
    }
  }

  /// Colours come from static getters, so after a switch every widget has to
  /// rebuild once to pick them up (const widgets included).
  void _rebuildAll() {
    void visit(Element el) {
      el.markNeedsBuild();
      el.visitChildren(visit);
    }
    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) {
    final dark = ThemeController.instance.isDark;
    AppColors.dark = dark;
    if (_lastDark != null && _lastDark != dark) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rebuildAll();
      });
    }
    _lastDark = dark;

    return MaterialApp(
      title: 'Aqua Drops',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      themeMode: ThemeController.instance.mode,
      locale: LocaleController.instance.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      initialRoute: widget.initialRoute,
      routes: {
        '/':            (_) => const SplashScreen(),
        '/login':       (_) => const LoginScreen(),
        '/super-admin': (_) => const SuperAdminDashboard(),
        '/home':        (_) => const OwnerHomeScreen(),
        '/register':    (_) => const RegistrationScreen(),
        '/account-status': (_) => const AccountStatusScreen(),
      },
    );
  }
}
