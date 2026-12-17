// PLACEHOLDER — logic only, no styling. Claude Chat replaces the build() UI;
// keep the class name, the route '/account-status' and the listen() logic.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_constants.dart';
import '../providers/auth_providers.dart';
import '../repositories/auth_repository.dart';

class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Approved (status → active) or super admin → leave this screen by itself.
    ref.listen<AsyncValue<Map<String, dynamic>?>>(myProfileStreamProvider, (_, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      final route = routeForProfile(profile);
      if (route != '/account-status') {
        Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);
      }
    });

    final status = ref.watch(myProfileStreamProvider).valueOrNull?['status'] as String?;
    final message = switch (status) {
      AppConstants.statusPending  => 'Your account is waiting for approval.',
      AppConstants.statusInactive => 'Your account is suspended. Please contact support.',
      AppConstants.statusRejected => 'Your registration was not approved.',
      _                           => 'Checking your account…',
    };

    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
              }
            },
            child: const Text('Sign out'),
          ),
        ]),
      ),
    );
  }
}
