import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../repositories/auth_repository.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/locale_controller.dart';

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
      final route = routeForProfile(profile);   // pending/inactive/rejected → /account-status
      if (mounted) Navigator.pushReplacementNamed(context, route);
    } catch (_) {
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status-bar icons so the clock and battery are readable on navy
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: FadeTransition(
          opacity: _fade,
          child: SafeArea(
            child: Stack(children: [
              // Logo + name, centred
              Center(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                  Text(AppConstants.appName,
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800,
                          color: Colors.white, letterSpacing: ls(-0.5))),
                ],
              )),
              // Footer credit
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: AppLocalizations.of(context).splashPoweredBy,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          letterSpacing: ls(0.4),
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ),
                      const TextSpan(
                        text: 'SK',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: ls(1.5),
                          color: Colors.white,
                        ),
                      ),
                    ]),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
