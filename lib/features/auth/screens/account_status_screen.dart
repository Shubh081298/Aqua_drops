import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../providers/auth_providers.dart';
import '../repositories/auth_repository.dart';

/// Shown to a signed-in owner whose account is not active:
///   pending   -> waiting for Super Admin approval
///   inactive  -> suspended by Super Admin
///   rejected  -> registration declined
///
/// Watches the user's own profile, so the moment the Super Admin approves the
/// account this screen forwards to the right home screen by itself.
class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Approved (status -> active) or super admin -> leave this screen.
    ref.listen<AsyncValue<Map<String, dynamic>?>>(myProfileStreamProvider,
        (_, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      final route = routeForProfile(profile);
      if (route != '/account-status') {
        Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);
      }
    });

    final status =
        ref.watch(myProfileStreamProvider).valueOrNull?['status'] as String? ??
            AppConstants.statusPending;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _Body(
          status: status,
          onSignOut: () async {
            await ref.read(authRepositoryProvider).signOut();
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(
                  context, '/login', (_) => false);
            }
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.status, required this.onSignOut});
  final String status;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String title, String message) =
        switch (status) {
      AppConstants.statusInactive => (
          Icons.block_rounded,
          AppColors.critical,
          'Account suspended',
          'Your account has been disabled by the administrator. '
              'Please contact Aqua Drops support to reactivate it.',
        ),
      AppConstants.statusRejected => (
          Icons.person_off_outlined,
          AppColors.critical,
          'Registration declined',
          'Your registration was not approved. '
              'Please contact Aqua Drops support for help.',
        ),
      _ => (
          Icons.hourglass_top_rounded,
          AppColors.warning,
          'Waiting for approval',
          'Thanks for registering! Your account is being reviewed. '
              'You will get access automatically as soon as it is approved '
              '- you can keep this screen open.',
        ),
    };
    final pending = status != AppConstants.statusInactive &&
        status != AppConstants.statusRejected;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: color),
            ),
            const SizedBox(height: 22),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors.textSecondary)),
            if (pending) ...[
              const SizedBox(height: 22),
              const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.4, color: AppColors.warning)),
            ],
            const SizedBox(height: 28),
            OutlinedButton.icon(
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_outlined, size: 18),
              label: const Text('Sign out',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
