import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../l10n/locale_controller.dart';

/// Shared page title block (same look as the login "Welcome back" heading).
/// Use at the top of every Super Admin and Owner page so all pages follow
/// the same format: bold navy title, muted subtitle, optional action on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  static Color get muted => AppColors.textSecondary;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 480;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  fontSize: narrow ? 22 : 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: ls(-0.5))),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                style: TextStyle(fontSize: 14, color: muted, height: 1.4)),
          ],
        ]),
      ),
      if (trailing != null) ...[const SizedBox(width: 12), trailing!],
    ]);
  }
}
