import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// Asks "Sign out?" with No / Yes. Returns true only when the user taps Yes.
Future<bool> confirmSignOut(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(l.signOutDialogSignOut,
          style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(l.signOutDialogYouWillNeedSign),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.no)),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.yes)),
      ],
    ),
  );
  return ok == true;
}
