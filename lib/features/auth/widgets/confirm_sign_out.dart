import 'package:flutter/material.dart';
import '../../../app_colors.dart';

/// Asks "Sign out?" with No / Yes. Returns true only when the user taps Yes.
Future<bool> confirmSignOut(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Sign out?',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: const Text('You will need to sign in again to use the app.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes')),
      ],
    ),
  );
  return ok == true;
}
