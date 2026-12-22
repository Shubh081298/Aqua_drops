import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/auth_error_text.dart';
import '../../../l10n/locale_controller.dart';

// ── Design tokens (login/register shared) ─────────────────────────────────────
Color get _kNavy       => AppColors.primary;       // #102D4A
Color get _kBlue       => AppColors.secondary;     // #1677B8
Color get _kBg         => AppColors.background;    // #F4F7FA
Color get _kBorder     => AppColors.border;        // #DCE4EC
const _kRadius     = 12.0;
const _kInputRadius = 10.0;
// Greys tuned for readability on the light background (>= 4.4:1 contrast)
Color get _kMuted      => AppColors.textSecondary;   // secondary text
Color get _kHint       => AppColors.dark ? const Color(0xFF7C8FA3) : const Color(0xFF647586);   // hints, footer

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
  String? _localError;

  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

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
    setState(() => _localError = null);
    final profile = await ref.read(loginProvider.notifier)
        .signIn(_emailCtrl.text, _passwordCtrl.text);
    if (!mounted) return;
    if (profile != null) {
      final role = profile['role'] as String? ?? AppConstants.roleOwner;
      ref.read(userRoleProvider.notifier).state        = role;
      ref.read(userDisplayNameProvider.notifier).state = profile['name'] as String?;
      // Pending / suspended / rejected owners go to the status screen, not an error.
      final route = routeForProfile(profile);
      Navigator.pushReplacementNamed(context, route);
    } else if (ref.read(loginProvider).error == null) {
      // Signed in, but the account has no profile document yet.
      setState(() => _localError =
          AppLocalizations.of(context).loginSignedButNoProfile);
    }
  }

  void _clearErrors() {
    if (_localError != null) setState(() => _localError = null);
    if (ref.read(loginProvider).error != null) {
      ref.read(loginProvider.notifier).clearError();
    }
  }

  /// Turns raw errors into short, readable messages.
  String _friendlyError(AppLocalizations l, String raw) {
    final r = raw.toLowerCase();
    if (r.contains('network') || r.contains('unavailable') || r.contains('socket')) {
      return l.loginNoInternetConnectionCheck;
    }
    if (r.contains('permission-denied')) {
      return l.loginWeCouldnTLoad;
    }
    if (raw.startsWith('[') || r.contains('exception')) {
      return l.loginSomethingWentWrongPlease;
    }
    return localizeAuthError(l, raw);
  }

  void _forgotPassword() {
    final l = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(l.resetPassword,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16,
              color: _kNavy)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(l.resetHint,
            style: TextStyle(fontSize: 13,
                color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: 'your@email.com',
            prefixIcon: Icon(Icons.email_outlined, size: 18,
                color: AppColors.textSecondary),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: BorderSide(color: _kBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: BorderSide(color: _kBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kInputRadius),
                borderSide: BorderSide(color: _kBlue, width: 1.5)),
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(l.cancel,
                style: TextStyle(color: AppColors.textSecondary))),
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
              content: Text(sent ? l.resetSent : l.resetFailed),
              backgroundColor: sent ? AppColors.success : AppColors.critical,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ));
          },
          child: Text(l.sendLink),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginProvider);
    final l     = AppLocalizations.of(context);
    final w     = MediaQuery.of(context).size.width;
    final isWide = w >= 860;

    return Scaffold(
      backgroundColor: isWide ? _kNavy : _kBg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: isWide
            ? _wideLayout(state, l)
            : _narrowLayout(state, l),
      ),
    );
  }

  // ── Desktop two-panel layout ───────────────────────────────────────────────
  Widget _wideLayout(dynamic state, AppLocalizations l) => Row(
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
              child: _formContent(state, l),
            ),
          ),
        ),
      )),
    ],
  );

  // ── Mobile single-column layout ───────────────────────────────────────────
  Widget _narrowLayout(dynamic state, AppLocalizations l) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(children: [
        // Compact branding header
        _CompactBrandHeader(),
        const SizedBox(height: 24),
        _formContent(state, l),
      ]),
    ),
  );

  // ── Shared form content ───────────────────────────────────────────────────
  Widget _formContent(dynamic state, AppLocalizations l) {
    final loading = state.isLoading as bool;
    final error   = _localError ??
        (state.error != null ? _friendlyError(l, state.error as String) : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Heading
        Text(l.loginWelcomeBack,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800,
                color: _kNavy, letterSpacing: ls(-0.5))),
        const SizedBox(height: 6),
        Text(l.loginSignAquaDropsAccount,
            style: TextStyle(fontSize: 15, color: _kMuted, height: 1.4)),
        const SizedBox(height: 20),

        // Language selector
        const _LanguageSelector(),
        const SizedBox(height: 22),

        // Form (role - admin or owner - is detected automatically after sign-in)
        Form(key: _formKey, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildField(
              controller: _emailCtrl,
              label: l.emailAddress,
              hint: 'you@example.com',
              icon: Icons.email_outlined,
              keyboard: TextInputType.emailAddress,
              action: TextInputAction.next,
              autofill: const [AutofillHints.email],
              enabled: !loading,
              validator: (v) {
                if (v == null || v.isEmpty) return l.emailRequired;
                if (!v.contains('@'))       return l.emailInvalid;
                return null;
              },
            ),
            const SizedBox(height: 16),

            _buildField(
              controller: _passwordCtrl,
              label: l.password,
              hint: l.loginEnterPassword,
              icon: Icons.lock_outline,
              obscure: _obscure,
              action: TextInputAction.done,
              onSubmitted: (_) => loading ? null : _login(),
              autofill: const [AutofillHints.password],
              enabled: !loading,
              suffixIcon: IconButton(
                tooltip: _obscure ? l.loginShowPassword : l.loginHidePassword,
                icon: Icon(_obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined, size: 20, color: _kMuted),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return l.passwordRequired;
                if (v.length < 6)           return l.passwordMinLength;
                return null;
              },
            ),

            // Forgot password
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading ? null : _forgotPassword,
                style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    foregroundColor: _kBlue),
                child: Text(l.forgotPassword,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),

            // Login error (shown right above the button so it is never off-screen)
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 14),
                      child: _ErrorBanner(message: error),
                    ),
            ),

            // Sign in button (spinner while signing in)
            SizedBox(height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _kNavy,
                  disabledBackgroundColor: _kNavy.withValues(alpha: 0.7),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(_kRadius)),
                ),
                onPressed: loading ? null : _login,
                child: loading
                    ? const SizedBox(width: 22, height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5))
                    : Text(l.signIn,
                        style: const TextStyle(fontSize: 15,
                            fontWeight: FontWeight.w700, letterSpacing: ls(0.1))),
              ),
            ),

            // Register link
            const SizedBox(height: 20),
            Wrap(alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l.loginDonTHaveAccount,
                  style: TextStyle(fontSize: 14, color: _kMuted)),
              GestureDetector(
                onTap: loading ? null : () => Navigator.pushNamed(context, '/register'),
                child: Text(l.loginCreateAccount,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                        color: _kBlue)),
              ),
            ]),
          ],
        )),

        const SizedBox(height: 32),
        Center(child: Text(l.loginCopyright,
            style: TextStyle(fontSize: 11, color: _kHint))),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboard = TextInputType.text,
    TextInputAction? action,
    ValueChanged<String>? onSubmitted,
    Iterable<String>? autofill,
    bool obscure = false,
    bool enabled = true,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(_kInputRadius),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Visible label above the field
        Text(label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                color: _kNavy)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboard,
          textInputAction: action,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofill,
          obscureText: obscure,
          enabled: enabled,
          onChanged: (_) => _clearErrors(),
          style: TextStyle(fontSize: 15, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 15, color: _kHint),
            prefixIcon: Icon(icon, size: 20, color: _kMuted),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: AppColors.card,
            border: border(_kBorder),
            enabledBorder: border(_kBorder),
            disabledBorder: border(_kBorder),
            focusedBorder: border(_kBlue, 1.5),
            errorBorder: border(AppColors.critical),
            focusedErrorBorder: border(AppColors.critical, 1.5),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          ),
          validator: validator,
        ),
      ],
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 24, offset: const Offset(0, 8)),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Image.asset(AppConstants.logoIcon,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.water_drop_outlined, color: Colors.white, size: 48)),
          ),
          const SizedBox(height: 28),
          Text(AppConstants.appName,
              style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800,
                  color: Colors.white, letterSpacing: ls(-0.5))),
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
      width: 88, height: 88,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(color: _kNavy.withValues(alpha: 0.10),
              blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Image.asset(AppConstants.logoIcon, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
              Icons.water_drop_outlined, color: _kNavy, size: 36)),
    ),
    const SizedBox(height: 14),
    Text(AppConstants.appName,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800,
            color: _kNavy, letterSpacing: ls(-0.4))),
    const SizedBox(height: 4),
    Text(AppConstants.appTagline,
        style: TextStyle(fontSize: 13, color: _kMuted),
        textAlign: TextAlign.center),
  ]);
}

// ── Language selector ──────────────────────────────────────────────────────────
class _LanguageSelector extends ConsumerWidget {
  const _LanguageSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).code;
    return Wrap(runSpacing: 8,
        children: LocaleController.supported.map((code) {
      final sel = lang == code;
      final l = LocaleController.names[code]!;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => ref.read(localeProvider).set(code),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: sel ? _kNavy : AppColors.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: sel ? _kNavy : _kBorder),
            ),
            child: Text(l, style: TextStyle(fontSize: 12,
                fontWeight: FontWeight.w700,
                color: sel ? Colors.white : _kMuted)),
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
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.tintRed,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.critical.withValues(alpha: 0.4)),
    ),
    child: Row(children: [
      const Icon(Icons.error_outline, color: AppColors.critical, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: const TextStyle(color: Color(0xFFB42318), fontSize: 13,
              fontWeight: FontWeight.w500))),
    ]),
  ));
}
