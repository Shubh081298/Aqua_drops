import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../l10n/app_localizations.dart';
import 'theme_controller.dart';
import '../l10n/locale_controller.dart';

/// Settings card: Light / Dark / System. Works on any settings page.
class AppearanceCard extends StatelessWidget {
  const AppearanceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = ThemeController.instance;
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.contrast_rounded, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(l.appearanceHeader,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary, letterSpacing: ls(1.0))),
          ]),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.cardSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              _seg(ctrl, AppThemeSetting.light,  l.appearanceLight,  Icons.light_mode_rounded),
              _seg(ctrl, AppThemeSetting.dark,   l.appearanceDark,   Icons.dark_mode_rounded),
              _seg(ctrl, AppThemeSetting.system, l.appearanceSystem, Icons.brightness_auto_rounded),
            ]),
          ),
          const SizedBox(height: 10),
          Text(
            ctrl.setting == AppThemeSetting.system
                ? l.appearanceFollowsPhoneSLight
                : l.appearanceSavedDeviceOnly,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }

  Widget _seg(ThemeController ctrl, AppThemeSetting v, String label, IconData icon) {
    final sel = ctrl.setting == v;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ctrl.set(v),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16,
                color: sel ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : AppColors.textSecondary))),
          ]),
        ),
      ),
    );
  }
}
