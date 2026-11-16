import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/app_strings.dart';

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
        duration: const Duration(milliseconds: 600));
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
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
            prefixIcon: const Icon(Icons.email_outlined, size: 18),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.t(lang, 'cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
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

    return Scaffold(
      backgroundColor: const Color(0xFFEEF4FB),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: w > 600 ? 440 : double.infinity),
                child: Column(children: [

                  // ── Logo + branding ────────────────────────────
                  Container(
                    width: 80, height: 80,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: AppColors.primary.withValues(alpha: 0.15),
                            blurRadius: 20, offset: const Offset(0, 6)),
                      ],
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Image.asset(AppConstants.logoIcon),
                  ),
                  const SizedBox(height: 16),
                  const Text(AppConstants.appName,
                      style: TextStyle(fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.5)),
                  const SizedBox(height: 4),
                  const Text(AppConstants.appTagline,
                      style: TextStyle(fontSize: 13,
                          color: AppColors.textSecondary)),
                  const SizedBox(height: 28),

                  // ── Language selector ──────────────────────────
                  Row(mainAxisAlignment: MainAxisAlignment.center,
                      children: _langs.map((l) {
                    final sel = lang == l;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: () =>
                            ref.read(languageProvider.notifier).state = l,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 7),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.primary : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: sel ? AppColors.primary : AppColors.border),
                            boxShadow: sel ? [BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.25),
                                blurRadius: 6, offset: const Offset(0, 2))] : [],
                          ),
                          child: Text(l, style: TextStyle(fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: sel ? Colors.white
                                  : AppColors.textSecondary)),
                        ),
                      ),
                    );
                  }).toList()),
                  const SizedBox(height: 24),

                  // ── Form card ──────────────────────────────────
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            blurRadius: 32, offset: const Offset(0, 10)),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
                    child: Form(key: _formKey, child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(AppStrings.t(lang, 'signInTitle'),
                            style: const TextStyle(fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary)),
                        const SizedBox(height: 20),

                        // Error banner
                        if (state.error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEBEB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: AppColors.critical.withValues(alpha: 0.5)),
                            ),
                            child: Row(children: [
                              const Icon(Icons.error_outline,
                                  color: AppColors.critical, size: 18),
                              const SizedBox(width: 8),
                              Expanded(child: Text(state.error!,
                                  style: const TextStyle(
                                      color: AppColors.critical, fontSize: 13))),
                            ]),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Email
                        _buildField(
                          controller: _emailCtrl,
                          label: AppStrings.t(lang, 'emailAddress'),
                          icon: Icons.email_outlined,
                          keyboard: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return AppStrings.t(lang, 'emailRequired');
                            }
                            if (!v.contains('@')) {
                              return AppStrings.t(lang, 'emailInvalid');
                            }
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
                                : Icons.visibility_outlined, size: 20),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return AppStrings.t(lang, 'passwordRequired');
                            }
                            if (v.length < 6) {
                              return AppStrings.t(lang, 'passwordMinLength');
                            }
                            return null;
                          },
                        ),

                        // Forgot password
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _forgotPassword,
                            style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4)),
                            child: Text(AppStrings.t(lang, 'forgotPassword'),
                                style: const TextStyle(
                                    color: AppColors.primary, fontSize: 13)),
                          ),
                        ),
                        const SizedBox(height: 4),

                        // Login button
                        SizedBox(height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: state.isLoading ? null : _login,
                            child: state.isLoading
                                ? const SizedBox(width: 22, height: 22,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2.5))
                                : Text(AppStrings.t(lang, 'signIn'),
                                    style: const TextStyle(fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2)),
                          ),
                        ),

                        // Role note
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F5FB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                            Text('🛡️  ${AppStrings.t(lang, 'admin')}',
                                style: const TextStyle(fontSize: 11,
                                    color: AppColors.textSecondary)),
                            const SizedBox(width: 16),
                            const Text('·', style: TextStyle(
                                color: AppColors.textDisabled)),
                            const SizedBox(width: 16),
                            Text('👤  ${AppStrings.t(lang, 'owner')}',
                                style: const TextStyle(fontSize: 11,
                                    color: AppColors.textSecondary)),
                          ]),
                        ),
                        const SizedBox(height: 6),
                        Center(child: Text(
                          AppStrings.t(lang, 'roleAuto'),
                          style: const TextStyle(fontSize: 11,
                              color: AppColors.textDisabled),
                        )),
                      ],
                    )),
                  ),

                  const SizedBox(height: 20),
                  const Text('© 2026 Aqua Drops · Smart Water Management',
                      style: TextStyle(fontSize: 11,
                          color: AppColors.textDisabled)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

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
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20, color: AppColors.textSecondary),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF7FAFF),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.critical),
        ),
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 16),
      ),
      validator: validator,
    );
  }
}
