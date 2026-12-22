// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';
import '../providers/auth_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/auth_error_text.dart';
import '../../../l10n/locale_controller.dart';

// ── Design tokens (mirror login_screen) ──────────────────────────────────────
Color get _kNavy       => AppColors.primary;    // #102D4A
Color get _kBlue       => AppColors.secondary;  // #1677B8
Color get _kBg         => AppColors.background; // #F4F7FA
Color get _kBorder     => AppColors.border;     // #DCE4EC
const _kRadius     = 12.0;
const _kInputRadius = 10.0;

class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _formKey     = GlobalKey<FormState>();
  final _nameCtr     = TextEditingController();
  final _emailCtr    = TextEditingController();
  final _phoneCtr    = TextEditingController();
  final _passCtr     = TextEditingController();
  final _confirmCtr  = TextEditingController();

  bool _obscurePass    = true;
  bool _obscureConfirm = true;
  bool _isLoading      = false;
  String? _errorMsg;

  @override
  void dispose() {
    _nameCtr.dispose();
    _emailCtr.dispose();
    _phoneCtr.dispose();
    _passCtr.dispose();
    _confirmCtr.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _isLoading = true; _errorMsg = null; });

    final ok = await ref.read(loginProvider.notifier).signUp(
      name:     _nameCtr.text,
      email:    _emailCtr.text,
      phone:    _phoneCtr.text,
      password: _passCtr.text,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _errorMsg  = ok ? null : ref.read(loginProvider).error;
    });
    if (!ok) return;
    // Signed in with status 'pending' → wait for Super Admin approval.
    ref.read(userRoleProvider.notifier).state        = AppConstants.roleOwner;
    ref.read(userDisplayNameProvider.notifier).state = _nameCtr.text.trim();
    Navigator.pushNamedAndRemoveUntil(context, '/account-status', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isWide = w >= 860;

    return Scaffold(
      backgroundColor: isWide ? _kNavy : _kBg,
      body: SafeArea(
        child: isWide ? _wideLayout() : _narrowLayout(),
      ),
    );
  }

  // ── Wide (two-panel) layout ────────────────────────────────────────────────
  Widget _wideLayout() {
    return Row(
      children: [
        // Left branding panel (40%)
        SizedBox(
          width: MediaQuery.of(context).size.width * 0.40,
          child: const _BrandingPanel(),
        ),
        // Right form panel (60%)
        Expanded(
          child: Container(
            color: _kBg,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 48, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _formContent(dense: false),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Narrow (single-column) layout ─────────────────────────────────────────
  Widget _narrowLayout() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const _CompactBrandHeader(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: _formContent(dense: true),
          ),
        ],
      ),
    );
  }

  // ── Shared form content ────────────────────────────────────────────────────
  Widget _formContent({required bool dense}) {
    final l = AppLocalizations.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Heading
          Text(
            l.registerCreateAccount,
            style: TextStyle(
              fontSize: dense ? 24 : 28,
              fontWeight: FontWeight.w700,
              color: _kNavy,
              letterSpacing: ls(-0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.registerStartMonitoringWaterLevels,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),

          SizedBox(height: dense ? 24 : 32),

          // Error banner
          if (_errorMsg != null) ...[
            _ErrorBanner(message: localizeAuthError(l, _errorMsg!)),
            const SizedBox(height: 16),
          ],

          // Full name
          _buildLabel(l.registerFullName),
          const SizedBox(height: 6),
          _buildField(
            controller: _nameCtr,
            hint: l.registerFullNameHint,
            icon: Icons.person_outline,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? l.registerFullNameRequired : null,
          ),

          const SizedBox(height: 16),

          // Email
          _buildLabel(l.registerEmailAddress),
          const SizedBox(height: 6),
          _buildField(
            controller: _emailCtr,
            hint: 'you@example.com',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.isEmpty) return l.registerEmailRequired;
              final re = RegExp(r'^[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}$');
              if (!re.hasMatch(v)) return l.registerEnterValidEmailAddress;
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Phone
          _buildLabel(l.registerPhoneNumber),
          const SizedBox(height: 6),
          _buildField(
            controller: _phoneCtr,
            hint: '+91 98765 43210',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? l.registerPhoneNumberRequired : null,
          ),

          const SizedBox(height: 16),

          // Password
          _buildLabel(l.registerPassword),
          const SizedBox(height: 6),
          _buildField(
            controller: _passCtr,
            hint: l.registerMin8Characters,
            icon: Icons.lock_outline,
            obscure: _obscurePass,
            suffix: IconButton(
              icon: Icon(
                _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
                color: AppColors.textDisabled,
              ),
              onPressed: () => setState(() => _obscurePass = !_obscurePass),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return l.registerPasswordRequired;
              if (v.length < 8) return l.registerPasswordMustAtLeast;
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Confirm password
          _buildLabel(l.registerConfirmPassword),
          const SizedBox(height: 6),
          _buildField(
            controller: _confirmCtr,
            hint: l.registerReEnterPassword,
            icon: Icons.lock_outline,
            obscure: _obscureConfirm,
            suffix: IconButton(
              icon: Icon(
                _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
                color: AppColors.textDisabled,
              ),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return l.registerPleaseConfirmPassword;
              if (v != _passCtr.text) return l.registerPasswordsDoNotMatch;
              return null;
            },
          ),

          SizedBox(height: dense ? 28 : 32),

          // Create Account button
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _register,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kBlue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _kBlue.withOpacity(0.6),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(_kInputRadius),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                  : Text(
                      l.registerCreateAccountButton,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: ls(0.3),
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          // Back to sign in
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l.registerAlreadyHaveAccount,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              GestureDetector(
                onTap: () => Navigator.pushReplacementNamed(context, '/login'),
                child: Text(
                  l.registerSignInLink,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _kBlue,
                    decoration: TextDecoration.underline,
                    decorationColor: _kBlue,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Role note
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _kBlue.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBlue.withOpacity(0.18)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: _kBlue.withOpacity(0.8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.registerNewAccountsRequireAdministrator,
                    style: TextStyle(
                      fontSize: 12,
                      color: _kNavy.withOpacity(0.7),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 14, color: AppColors.textDisabled),
        prefixIcon: Icon(icon, size: 18, color: AppColors.textDisabled),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: BorderSide(color: _kBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: BorderSide(color: _kBlue, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: BorderSide(color: Colors.red[400]!, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: BorderSide(color: Colors.red[400]!, width: 1.6),
        ),
        errorStyle: const TextStyle(fontSize: 12),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Branding panel — navy left panel (identical to login)
// ════════════════════════════════════════════════════════════════════════════
class _BrandingPanel extends StatelessWidget {
  const _BrandingPanel();

  @override
  Widget build(BuildContext context) => Container(
    color: _kNavy,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 56),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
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
            style: TextStyle(fontSize: 16, color: Colors.white70, height: 1.5)),
      ],
    ),
  );
}

// ════════════════════════════════════════════════════════════════════════════
// Compact brand header for narrow screens
// ════════════════════════════════════════════════════════════════════════════
class _CompactBrandHeader extends StatelessWidget {
  const _CompactBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _kNavy,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 18, offset: const Offset(0, 6)),
              ],
            ),
            padding: const EdgeInsets.all(12),
            child: Image.asset(AppConstants.logoIcon,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(
                    Icons.water_drop_outlined, color: _kNavy, size: 36)),
          ),
          const SizedBox(height: 14),
          Text(AppConstants.appName,
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: ls(-0.4),
              )),
          const SizedBox(height: 4),
          Text(AppLocalizations.of(context).registerCreateAccount,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 14,
              )),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Error banner
// ════════════════════════════════════════════════════════════════════════════
class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: Colors.red[600]),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: Colors.red[700]),
            ),
          ),
        ],
      ),
    );
  }
}
