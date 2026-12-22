import 'package:flutter/material.dart';
import '../app_colors.dart';
import 'app_localizations.dart';
import 'locale_controller.dart';

/// Settings card: English / मराठी / हिंदी. Same look as AppearanceCard.
/// The choice is cached on the phone and saved on the account
/// (users/{uid}.language) by LocaleController.
class LanguageCard extends StatelessWidget {
  const LanguageCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = LocaleController.instance;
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
            Icon(Icons.translate_rounded, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(l.languageHeader,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary, letterSpacing: ls(1.0))),
            ),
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
              for (final code in LocaleController.supported) _seg(ctrl, code),
            ]),
          ),
          const SizedBox(height: 10),
          Text(l.languageSavedOnAccount,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }

  Widget _seg(LocaleController ctrl, String code) {
    final sel = ctrl.code == code;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ctrl.set(code),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(LocaleController.names[code]!,
              textAlign: TextAlign.center,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                  color: sel ? Colors.white : AppColors.textSecondary)),
        ),
      ),
    );
  }
}
