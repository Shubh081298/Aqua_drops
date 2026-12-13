import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/app_strings.dart';

// ── Design tokens (login/register shared) ─────────────────────────────────────
const _kNavy       = AppColors.primary;       // #102D4A
const _kBlue       = AppColors.secondary;     // #1677B8
const _kBg         = AppColors.background;    // #F4F7FA
const _kBorder     = AppColors.border;        // #DCE4EC
const _kRadius     = 12.0;
const _kInputRadius = 10.0;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _formKey      = GlobalKey<FormState>();
  bool  _obscure      = true;

  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  static const _langs = ['EN', 'मराठी', 'हिन्दी'];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 500));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _emailCtrl.dispose(); _passwordCtrl.dispose(); _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final profile = await ref.read(loginProvider.notifier)
        .signIn(_emailCtrl.text, _passwordCtrl.text);
    if (!mounted) return;
    if (profile != null) {
      final role = profile['role'] as String? ?? AppConstants.roleOwner;
      ref.read(userRoleProvider.notifier).state        = role;
      ref.read(userDisplayNameProvider.notifier).state = profile['name'] as String?;
      final route = role == AppConstants.roleSuperAdmin ? '/super-admin' : '/home';
      Navigator.pushReplacementNamed(context, route);
    }
  }

  void _forgotPassword() {
    final lang = ref.read(languageProvider);
    final ctrl = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(AppStrings.t(lang, 'resetPassword'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16,
              color: _kNavy)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(AppStrings.t(lang, 'resetHint'),
            style: const TextStyle(fontSize: 13,
                color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: 'your@email.com',
            prefixIcon: const Icon(Icons.email_outlined, size: 18,
                color: AppColors.textSecondary),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: const BorderSide(color: _kBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: const BorderSide(color: _kBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: const BorderSide(color: _kBlue, width: 1.5)),
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.t(lang, 'cancel'),
                style: const TextStyle(color: AppColors.textSecondary))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kNavy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          onPressed: () async {
            Navigator.pop(ctx);
            final sent = await ref.read(loginProvider.notifier)
                .sendPasswordReset(ctrl.text);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(AppStrings.t(lang,
                  sent ? 'resetSent' : 'resetFailed')),
              backgroundColor: sent ? AppColors.success : AppColors.critical,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ));
          },
          child: Text(AppStrings.t(lang, 'sendLink')),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginProvider);
    final lang  = ref.watch(languageProvider);
    final w     = MediaQuery.of(context).size.width;
    final isWide = w >= 860;

    return Scaffold(
      backgroundColor: isWide ? _kNavy : _kBg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: isWide
            ? _wideLayout(state, lang)
            : _narrowLayout(state, lang),
      ),
    );
  }

  // ── Desktop two-panel layout ───────────────────────────────────────────────
  Widget _wideLayout(dynamic state, String lang) => Row(
    children: [
      // Left branding panel
      Expanded(flex: 5, child: _BrandingPanel()),
      // Right form panel
      Expanded(flex: 5, child: Container(
        color: _kBg,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: _formContent(state, lang),
            ),
          ),
        ),
      )),
    ],
  );

  // ── Mobile single-column layout ───────────────────────────────────────────
  Widget _narrowLayout(dynamic state, String lang) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(children: [
        // Compact branding header
        _CompactBrandHeader(),
        const SizedBox(height: 28),
        _formContent(state, lang),
      ]),
    ),
  );

  // ── Shared form content ───────────────────────────────────────────────────
  Widget _formContent(dynamic state, String lang) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Heading
      Text('Welcome back',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800,
              color: _kNavy, letterSpacing: -0.5)),
      const SizedBox(height: 6),
      Text('Sign in to your Aqua Drops account',
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary,
              height: 1.4)),
      const SizedBox(height: 28),

      // Language selector
      _LanguageSelector(langs: _langs),
      const SizedBox(height: 24),

      // Form
      Form(key: _formKey, child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Error banner
          if (state.error != null) ...[
            _ErrorBanner(message: state.error!),
            const SizedBox(height: 16),
          ],

          // Email
          _buildField(
            controller: _emailCtrl,
            label: AppStrings.t(lang, 'emailAddress'),
            icon: Icons.email_outlined,
            keyboard: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.isEmpty) return AppStrings.t(lang, 'emailRequired');
              if (!v.contains('@'))       return AppStrings.t(lang, 'emailInvalid');
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Password
          _buildField(
            controller: _passwordCtrl,
            label: AppStrings.t(lang, 'password'),
            icon: Icons.lock_outline,
            obscure: _obscure,
            suffixIcon: IconButton(
              icon: Icon(_obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined, size: 20,
                  color: AppColors.textSecondary),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return AppStrings.t(lang, 'passwordRequired');
              if (v.length < 6)           return AppStrings.t(lang, 'passwordMinLength');
              return null;
            },
          ),

          // Forgot password
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _forgotPassword,
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  foregroundColor: _kBlue),
              child: Text(AppStrings.t(lang, 'forgotPassword'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 4),

          // Sign in button
          SizedBox(height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _kNavy,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(_kRadius)),
              ),
              onPressed: state.isLoading ? null : _login,
              child: state.isLoading
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Text(AppStrings.t(lang, 'signIn'),
                      style: const TextStyle(fontSize: 15,
                          fontWeight: FontWeight.w700, letterSpacing: 0.1)),
            ),
          ),

          // Register link
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text("Don't have an account? ",
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/register'),
              child: const Text('Create account',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                      color: _kBlue)),
            ),
          ]),

          // Role note
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _kNavy.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBorder),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('🛡️  ${AppStrings.t(lang, 'admin')}',
                  style: const TextStyle(fontSize: 11,
                      color: AppColors.textSecondary)),
              const SizedBox(width: 16),
              const Text('·',
                  style: TextStyle(color: AppColors.textDisabled)),
              const SizedBox(width: 16),
              Text('👤  ${AppStrings.t(lang, 'owner')}',
                  style: const TextStyle(fontSize: 11,
                      color: AppColors.textSecondary)),
            ]),
          ),
          const SizedBox(height: 6),
          Center(child: Text(
            AppStrings.t(lang, 'roleAuto'),
            style: const TextStyle(fontSize: 11, color: AppColors.textDisabled),
          )),
        ],
      )),

      const SizedBox(height: 32),
      const Center(child: Text('© 2026 Aqua Drops · Smart Water Management',
          style: TextStyle(fontSize: 11, color: AppColors.textDisabled))),
    ],
  );

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboard = TextInputType.text,
    bool obscure = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(_kInputRadius),
      borderSide: const BorderSide(color: _kBorder),
    );
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 14,
            color: AppColors.textSecondary),
        prefixIcon: Icon(icon, size: 18, color: AppColors.textSecondary),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: const BorderSide(color: _kBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: const BorderSide(color: AppColors.critical),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: const BorderSide(color: AppColors.critical, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      ),
      validator: validator,
    );
  }
}

// ── Left branding panel (desktop) ─────────────────────────────────────────────
class _BrandingPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    color: _kNavy,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 56),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Logo
          Container(
            width: 120, height: 120,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2), width: 1.5),
            ),
            padding: const EdgeInsets.all(22),
            child: Image.asset(AppConstants.logoIcon,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.water_drop_outlined, color: Colors.white, size: 48)),
          ),
          const SizedBox(height: 28),
          const Text(AppConstants.appName,
              style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800,
                  color: Colors.white, letterSpacing: -0.5)),
          const SizedBox(height: 10),
          const Text(AppConstants.appTagline,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16,
                  color: Colors.white70, height: 1.5)),
        ],
      ),
    ),
  );
}

// ── Compact header for mobile ──────────────────────────────────────────────────
class _CompactBrandHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(children: [
    Container(
      width: 64, height: 64,
      decoration: BoxDecoration(
        color: _kNavy,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(12),
      child: Image.asset(AppConstants.logoIcon, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
              Icons.water_drop_outlined, color: Colors.white, size: 28)),
    ),
    const SizedBox(height: 12),
    const Text(AppConstants.appName,
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
            color: _kNavy, letterSpacing: -0.4)),
    const SizedBox(height: 4),
    const Text(AppConstants.appTagline,
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        textAlign: TextAlign.center),
  ]);
}

// ── Language selector ──────────────────────────────────────────────────────────
class _LanguageSelector extends ConsumerWidget {
  const _LanguageSelector({required this.langs});
  final List<String> langs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    return Row(mainAxisAlignment: MainAxisAlignment.start,
        children: langs.map((l) {
      final sel = lang == l;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => ref.read(languageProvider.notifier).state = l,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: sel ? _kNavy : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: sel ? _kNavy : _kBorder),
            ),
            child: Text(l, style: TextStyle(fontSize: 12,
                fontWeight: FontWeight.w700,
                color: sel ? Colors.white : AppColors.textSecondary)),
          ),
        ),
      );
    }).toList());
  }
}

// ── Error banner ───────────────────────────────────────────────────────────────
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEBEB),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.critical.withValues(alpha: 0.4)),
    ),
    child: Row(children: [
      const Icon(Icons.error_outline, color: AppColors.critical, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: const TextStyle(color: AppColors.critical, fontSize: 13))),
    ]),
  );
}
