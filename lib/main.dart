import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/auth/screens/account_status_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/registration_screen.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/super_admin/screens/super_admin_dashboard.dart';
import 'features/user/screens/owner_home_screen.dart';
import 'firebase_options.dart';
import 'app_colors.dart';
import 'services/notification_service.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await NotificationService.init(messengerKey: _messengerKey);
  runApp(const ProviderScope(child: AquaDropsApp()));
}

class AquaDropsApp extends StatelessWidget {
  const AquaDropsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aqua Drops',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      initialRoute: '/',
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
