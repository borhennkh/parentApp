import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/auth_service.dart';
import 'register_screen.dart';
import 'home_screen.dart';
import 'onboarding/onboarding_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passFocus = FocusNode();
  final _authService = AuthService();

  bool _obscure = true;
  bool _loading = false;
  bool _remember = false;

  late AnimationController _ac;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fade = CurvedAnimation(parent: _ac, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ac, curve: Curves.easeOutCubic));
    _ac.forward();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    _ac.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _emailCtrl.text.contains('@') &&
      _emailCtrl.text.contains('.') &&
      _passCtrl.text.length >= 6;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    
    // Step 1: Test connection to Keycloak
    debugPrint("🔐🔐🔐 AUTH >>> Step 1: Testing connection to Keycloak...");
    final canConnect = await _authService.testConnection();
    
    if (!canConnect) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Cannot reach Keycloak server. Check network and logs.'),
          backgroundColor: AppColors.softRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }
    
    // Step 2: Login to Keycloak
    debugPrint("🔐🔐🔐 AUTH >>> Step 2: Attempting Keycloak login...");
    final loginSuccess = await _authService.login(
      _emailCtrl.text.trim(),
      _passCtrl.text,
    );
    
    if (!loginSuccess) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Invalid credentials. Check console logs for details.'),
          backgroundColor: AppColors.softRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 5),
        ),
      );
      debugPrint("🔐🔐🔐 AUTH >>> ❌ Login failed - Check logs above for details");
      return;
    }
    
    debugPrint("🔐🔐🔐 AUTH >>> ✅ Keycloak login successful!");
    
    // Step 3: Fetch parent profile from backend
    debugPrint("🔐🔐🔐 AUTH >>> Step 3: Fetching parent profile from backend...");
    final parentProfile = await _authService.fetchParentProfile();
    
    if (!mounted) return;
    setState(() => _loading = false);
    
    if (parentProfile != null) {
      // Success! Parent profile fetched
      debugPrint("🔐🔐🔐 AUTH >>> ✅ COMPLETE FLOW SUCCESS!");
      debugPrint("🔐🔐🔐 AUTH >>> Parent ID: ${parentProfile['id']}");
      debugPrint("🔐🔐🔐 AUTH >>> Username: ${parentProfile['username']}");
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Welcome ${parentProfile['username']}!\nProfile synced with backend.',
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 2),
        ),
      );
      
      // Check if onboarding was completed for THIS USER (from local storage)
      final prefs = await SharedPreferences.getInstance();
      final keycloakId = parentProfile['keycloakId'];
      final hasCompletedOnboarding = prefs.getBool('onboarding_completed_$keycloakId') ?? false;
      
      debugPrint("🔐🔐🔐 AUTH >>> hasCompletedOnboarding for user $keycloakId: $hasCompletedOnboarding");
      
      // Navigate to Onboarding or Home Screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => hasCompletedOnboarding
              ? HomeScreen(parentProfile: parentProfile)
              : const OnboardingController(),
        ),
      );
      
    } else {
      // Backend call failed (401 or error)
      debugPrint("🔐🔐🔐 AUTH >>> ❌ Failed to fetch parent profile");
      debugPrint("🔐🔐🔐 AUTH >>> This could mean:");
      debugPrint("🔐🔐🔐 AUTH >>> - Backend is not running");
      debugPrint("🔐🔐🔐 AUTH >>> - JWT validation failed");
      debugPrint("🔐🔐🔐 AUTH >>> - Token issuer mismatch");
      debugPrint("🔐🔐🔐 AUTH >>> - CORS not enabled");
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Login succeeded but backend sync failed.\nCheck console logs.',
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  // ══════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final h = mq.size.height;
    final top = mq.padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            // ── Gradient background ──
            _bg(h),

            // ── Curved white bottom ──
            Positioned(
              top: h * 0.36,
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFF8F7FC),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
              ),
            ),

            // ── Scrollable content ──
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: h - top),
                  child: FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        children: [
                          _header(h),
                          Transform.translate(
                            offset: const Offset(0, -24),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Column(
                                children: [
                                  _card(),
                                  const SizedBox(height: 24),
                                  _footer(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  BACKGROUND
  // ══════════════════════════════════════════════════════════
  Widget _bg(double h) {
    return Container(
      height: h * 0.45,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF6B5FA0),
            Color(0xFF5E548E),
            Color(0xFF4A4274),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  HEADER   — branded purple area
  // ══════════════════════════════════════════════════════════
  Widget _header(double h) {
    return SizedBox(
      height: h * 0.30,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Glass icon container
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: Colors.white.withOpacity(0.10),
              border: Border.all(
                color: Colors.white.withOpacity(0.20),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const Icon(
                  Icons.shield_outlined,
                  size: 30,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'Parent Guide',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            'Your child\'s safety, simplified.',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.white.withOpacity(0.85),
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  CARD   — form area
  // ══════════════════════════════════════════════════════════
  Widget _card() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5E548E).withOpacity(0.08),
            blurRadius: 40,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title row
              const Text(
                'Sign in to continue',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Secure access to your parental dashboard.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.secondaryText.withOpacity(0.75),
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 24),

              // Email
              _label('Email address'),
              const SizedBox(height: 6),
              _emailField(),

              const SizedBox(height: 16),

              // Password
              _label('Password'),
              const SizedBox(height: 6),
              _passwordField(),

              const SizedBox(height: 12),

              // Remember / Forgot
              _rememberForgot(),

              const SizedBox(height: 22),

              // Submit
              _loginBtn(),

              const SizedBox(height: 16),

              // Biometric
              _biometric(),

              const SizedBox(height: 18),

              // Divider
              _divider('or continue with'),

              const SizedBox(height: 16),

              // Social
              _socials(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Input label ──
  Widget _label(String t) {
    return Text(
      t,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryText,
        letterSpacing: 0.1,
      ),
    );
  }

  // ── Shared input decoration ──
  InputDecoration _deco({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    const bdr = Color(0xFFE6E5ED);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 14,
        color: AppColors.secondaryText.withOpacity(0.45),
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 14, right: 10),
        child: Icon(icon, size: 20, color: AppColors.secondaryText),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFAFAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: bdr),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: bdr),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.deepPurple, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.softRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.softRed, width: 1.5),
      ),
    );
  }

  Widget _emailField() {
    return TextFormField(
      controller: _emailCtrl,
      focusNode: _emailFocus,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      onChanged: (_) => setState(() {}),
      onFieldSubmitted: (_) => _passFocus.requestFocus(),
      style: const TextStyle(fontSize: 15),
      decoration: _deco(hint: 'you@email.com', icon: Icons.mail_outline_rounded),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Enter your email';
        if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email';
        return null;
      },
    );
  }

  Widget _passwordField() {
    return TextFormField(
      controller: _passCtrl,
      focusNode: _passFocus,
      obscureText: _obscure,
      textInputAction: TextInputAction.done,
      onChanged: (_) => setState(() {}),
      onFieldSubmitted: (_) => _submit(),
      style: const TextStyle(fontSize: 15),
      decoration: _deco(
        hint: '••••••••',
        icon: Icons.lock_outline_rounded,
        suffix: GestureDetector(
          onTap: () => setState(() => _obscure = !_obscure),
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(
              _obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: AppColors.secondaryText,
            ),
          ),
        ),
      ),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Enter your password';
        if (v.length < 6) return 'Min 6 characters';
        return null;
      },
    );
  }

  // ── Remember me / Forgot ──
  Widget _rememberForgot() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => setState(() => _remember = !_remember),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: _remember ? AppColors.deepPurple : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: _remember
                        ? AppColors.deepPurple
                        : const Color(0xFFC5C5CF),
                    width: 1.5,
                  ),
                ),
                child: _remember
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 6),
              const Text(
                'Remember me',
                style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
              ),
            ],
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () {},
          child: const Text(
            'Forgot password?',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.deepPurple,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ── Login button ──
  Widget _loginBtn() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: _canSubmit
              ? const LinearGradient(
                  colors: [Color(0xFF6F63A8), Color(0xFF5E548E)],
                )
              : null,
          color: _canSubmit ? null : const Color(0xFFD2CFE0),
          boxShadow: _canSubmit
              ? [
                  BoxShadow(
                    color: AppColors.deepPurple.withOpacity(0.30),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _canSubmit && !_loading ? _submit : null,
            child: Center(
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text(
                      'Log In',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Biometric ──
  Widget _biometric() {
    return GestureDetector(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Biometrics available after first login'),
            backgroundColor: AppColors.deepPurple,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            margin: const EdgeInsets.all(16),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F1FA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fingerprint_rounded,
                size: 22, color: AppColors.deepPurple.withOpacity(0.7)),
            const SizedBox(width: 8),
            Text(
              'Sign in with biometrics',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.deepPurple.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Divider ──
  Widget _divider(String t) {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFE6E5ED), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            t,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.secondaryText.withOpacity(0.55),
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFE6E5ED), height: 1)),
      ],
    );
  }

  // ── Social buttons ──
  Widget _socials() {
    return Row(
      children: [
        Expanded(child: _socialBtn('G', 'Google', false)),
        const SizedBox(width: 12),
        Expanded(child: _socialBtn('', 'Apple', true)),
      ],
    );
  }

  Widget _socialBtn(String icon, String label, bool apple) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {},
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE6E5ED)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (apple)
                const Icon(Icons.apple, size: 20, color: AppColors.primaryText)
              else
                const Text(
                  'G',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  FOOTER   — trust badges + signup
  // ══════════════════════════════════════════════════════════
  Widget _footer() {
    return Column(
      children: [
        // Trust chips
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _chip(Icons.lock_outline_rounded, '256-bit SSL'),
            _dot(),
            _chip(Icons.verified_user_outlined, 'GDPR'),
            _dot(),
            _chip(Icons.shield_outlined, 'SOC 2'),
          ],
        ),

        const SizedBox(height: 20),

        // Sign up
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'New here?  ',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.secondaryText.withOpacity(0.75),
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const RegisterScreen(),
                  ),
                );
              },
              child: const Text(
                'Create an account',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.deepPurple,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),
      ],
    );
  }

  Widget _chip(IconData icon, String t) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.softTeal),
        const SizedBox(width: 4),
        Text(
          t,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText.withOpacity(0.65),
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _dot() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: 3,
        height: 3,
        decoration: BoxDecoration(
          color: AppColors.secondaryText.withOpacity(0.3),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
