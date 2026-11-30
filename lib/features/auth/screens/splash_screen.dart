import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../repositories/auth_repository.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 800));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
    _checkAuth();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;
    try {
      final user = await FirebaseAuth.instance.authStateChanges().first;
      if (user == null) {
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
        return;
      }
      final repo    = ref.read(authRepositoryProvider);
      final profile = await repo.getUserProfile(user.uid);
      if (!mounted) return;
      final role = profile?['role'] as String? ?? AppConstants.roleOwner;
      ref.read(userRoleProvider.notifier).state        = role;
      ref.read(userDisplayNameProvider.notifier).state = profile?['name'] as String?;
      final route = role == AppConstants.roleSuperAdmin ? '/super-admin' : '/home';
      if (mounted) Navigator.pushReplacementNamed(context, route);
    } catch (_) {
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: FadeTransition(
        opacity: _fade,
        child: Center(child: SingleChildScrollView(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logo
            Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 24, offset: const Offset(0, 8)),
                ],
              ),
              padding: const EdgeInsets.all(10),
              child: Image.asset(AppConstants.logoIcon),
            ),
            const SizedBox(height: 24),
            const Text(AppConstants.appName,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800,
                    color: Colors.white, letterSpacing: -0.5)),
            const SizedBox(height: 6),
            Text(AppConstants.appTagline,
                style: TextStyle(fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.75))),
            const SizedBox(height: 56),
            SizedBox(width: 32, height: 32,
                child: CircularProgressIndicator(
                    color: Colors.white.withValues(alpha: 0.6),
                    strokeWidth: 2.5)),
          ],
        ))),
      ),
    );
  }
}
