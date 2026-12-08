// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../providers/auth_providers.dart';

// ── Design tokens (mirror login_screen) ──────────────────────────────────────
const _kNavy       = AppColors.primary;    // #102D4A
const _kBlue       = AppColors.secondary;  // #1677B8
const _kBg         = AppColors.background; // #F4F7FA
const _kBorder     = AppColors.border;     // #DCE4EC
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

    // TODO: implement registration via auth_repository.signUp()
    // For now, show a friendly message that account creation is coming
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() { _isLoading = false; });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Account registration is coming soon. '
            'Please contact your administrator.'),
        backgroundColor: _kBlue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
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
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Heading
          Text(
            'Create your account',
            style: TextStyle(
              fontSize: dense ? 24 : 28,
              fontWeight: FontWeight.w700,
              color: _kNavy,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start monitoring your water levels today.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
              height: 1.4,
            ),
          ),

          SizedBox(height: dense ? 24 : 32),

          // Error banner
          if (_errorMsg != null) ...[
            _ErrorBanner(message: _errorMsg!),
            const SizedBox(height: 16),
          ],

          // Full name
          _buildLabel('Full Name'),
          const SizedBox(height: 6),
          _buildField(
            controller: _nameCtr,
            hint: 'Shubham Kumar',
            icon: Icons.person_outline,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Full name is required' : null,
          ),

          const SizedBox(height: 16),

          // Email
          _buildLabel('Email Address'),
          const SizedBox(height: 6),
          _buildField(
            controller: _emailCtr,
            hint: 'you@example.com',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Email is required';
              final re = RegExp(r'^[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}$');
              if (!re.hasMatch(v)) return 'Enter a valid email address';
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Phone
          _buildLabel('Phone Number'),
          const SizedBox(height: 6),
          _buildField(
            controller: _phoneCtr,
            hint: '+91 98765 43210',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Phone number is required' : null,
          ),

          const SizedBox(height: 16),

          // Password
          _buildLabel('Password'),
          const SizedBox(height: 6),
          _buildField(
            controller: _passCtr,
            hint: 'Min. 8 characters',
            icon: Icons.lock_outline,
            obscure: _obscurePass,
            suffix: IconButton(
              icon: Icon(
                _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
                color: Colors.grey[500],
              ),
              onPressed: () => setState(() => _obscurePass = !_obscurePass),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Password is required';
              if (v.length < 8) return 'Password must be at least 8 characters';
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Confirm password
          _buildLabel('Confirm Password'),
          const SizedBox(height: 6),
          _buildField(
            controller: _confirmCtr,
            hint: 'Re-enter your password',
            icon: Icons.lock_outline,
            obscure: _obscureConfirm,
            suffix: IconButton(
              icon: Icon(
                _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
                color: Colors.grey[500],
              ),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please confirm your password';
              if (v != _passCtr.text) return 'Passwords do not match';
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
                  : const Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          // Back to sign in
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Already have an account? ',
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
              GestureDetector(
                onTap: () => Navigator.pushReplacementNamed(context, '/login'),
                child: const Text(
                  'Sign In',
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
                    'New accounts require administrator approval before access is granted.',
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
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Color(0xFF374151),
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
        hintStyle: TextStyle(fontSize: 14, color: Colors.grey[400]),
        prefixIcon: Icon(icon, size: 18, color: Colors.grey[500]),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: const BorderSide(color: _kBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kInputRadius),
          borderSide: const BorderSide(color: _kBlue, width: 1.6),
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
  Widget build(BuildContext context) {
    return Container(
      color: _kNavy,
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo + wordmark
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _kBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.water_drop,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AquaDrops',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      )),
                  Text('Water Level Monitor',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      )),
                ],
              ),
            ],
          ),

          const SizedBox(height: 48),

          // Tagline
          const Text(
            'Smart water management\nfor every home.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1.3,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Join thousands of households monitoring\ntheir water levels in real time.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.65),
              fontSize: 14,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 40),

          // Tank illustration
          const _WaterTankIllustration(),

          const Spacer(),

          // Feature points
          _featurePoint(Icons.notifications_active_outlined,
              'Instant alerts', 'Get notified when tanks are low or full'),
          const SizedBox(height: 16),
          _featurePoint(Icons.bolt_outlined,
              'Auto motor control', 'Pumps activate automatically as needed'),
          const SizedBox(height: 16),
          _featurePoint(Icons.bar_chart_outlined,
              'Usage history', 'Track consumption patterns over time'),
        ],
      ),
    );
  }

  Widget _featurePoint(IconData icon, String title, String sub) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white70, size: 18),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                )),
            Text(sub,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.55),
                  fontSize: 11,
                )),
          ],
        ),
      ],
    );
  }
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
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _kBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.water_drop, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 12),
          const Text('AquaDrops',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: 4),
          Text('Create your account',
              style: TextStyle(
                color: Colors.white.withOpacity(0.65),
                fontSize: 13,
              )),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Water tank illustration (CustomPainter)
// ════════════════════════════════════════════════════════════════════════════
class _WaterTankIllustration extends StatelessWidget {
  const _WaterTankIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: CustomPaint(
        painter: _TankPainter(),
        size: const Size(double.infinity, 160),
      ),
    );
  }
}

class _TankPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final tankW = size.width * 0.55;
    final tankH = size.height * 0.78;
    final left = cx - tankW / 2;
    final top  = (size.height - tankH) / 2;

    // Tank shell
    final shellPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final tankRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, tankW, tankH),
      const Radius.circular(10),
    );
    canvas.drawRRect(tankRect, shellPaint);
    canvas.drawRRect(tankRect, borderPaint);

    // Water fill (~75%)
    final fillLevel = 0.75;
    final fillTop   = top + tankH * (1 - fillLevel);
    final waterPaint = Paint()
      ..color = _kBlue.withOpacity(0.55)
      ..style = PaintingStyle.fill;

    final waterRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(left + 1, fillTop, tankW - 2, tankH - (fillTop - top)),
      bottomLeft:  const Radius.circular(9),
      bottomRight: const Radius.circular(9),
    );
    canvas.drawRRect(waterRect, waterPaint);

    // Wave line
    final wavePaint = Paint()
      ..color = Colors.white.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final wavePath = Path()..moveTo(left + 1, fillTop);
    final waveSegW = (tankW - 2) / 4;
    for (int i = 0; i < 4; i++) {
      final x0 = left + 1 + i * waveSegW;
      wavePath.quadraticBezierTo(
        x0 + waveSegW / 2, fillTop + (i.isEven ? -5 : 5),
        x0 + waveSegW, fillTop,
      );
    }
    canvas.drawPath(wavePath, wavePaint);

    // Level label
    final tp = TextPainter(
      text: TextSpan(
        text: '75%',
        style: TextStyle(
          color: Colors.white.withOpacity(0.9),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, fillTop + 8));

    // Pipe on top
    final pipePaint = Paint()
      ..color = Colors.white.withOpacity(0.25)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(cx - 7, top - 14, 14, 15),
      pipePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
