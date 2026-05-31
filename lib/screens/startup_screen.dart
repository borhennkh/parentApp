import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';
import 'main_shell.dart';
import 'onboarding/onboarding_controller.dart';

// Auth gradient shared by splash, login header, and register header.
const kAuthGradientColors = [
  AppColors.authGradStart,
  AppColors.authGradMid,
  AppColors.authGradEnd,
];

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen>
    with TickerProviderStateMixin {
  final _authService = AuthService();

  late final AnimationController _enterCtrl;
  late final AnimationController _dotsCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<double> _taglineFade;

  @override
  void initState() {
    super.initState();

    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: const Interval(0.0, 0.68, curve: Curves.elasticOut),
      ),
    );
    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: const Interval(0.0, 0.38, curve: Curves.easeOut),
      ),
    );
    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: const Interval(0.32, 0.72, curve: Curves.easeOut),
      ),
    );
    _taglineFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: const Interval(0.52, 0.92, curve: Curves.easeOut),
      ),
    );

    _enterCtrl.forward();
    _checkLoginStatus();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _dotsCtrl.dispose();
    super.dispose();
  }

  // ── Auth logic (unchanged from original) ─────────────────────────────────

  Future<void> _checkLoginStatus() async {
    // Minimum hold so the brand moment registers before navigating.
    await Future.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;

    debugPrint('🔐🔐🔐 AUTH >>> Checking persistent login...');
    final isLoggedIn = await _authService.isLoggedIn();

    if (isLoggedIn) {
      debugPrint('🔐🔐🔐 AUTH >>> ✅ Found existing token, fetching profile...');
      final parentProfile = await _authService.fetchParentProfile();
      if (!mounted) return;

      if (parentProfile != null) {
        debugPrint('🔐🔐🔐 AUTH >>> ✅ Persistent login success!');
        final prefs = await SharedPreferences.getInstance();
        final keycloakId = parentProfile['keycloakId'];
        final hasCompletedOnboarding =
            prefs.getBool('onboarding_completed_$keycloakId') ?? false;
        debugPrint(
            '🔐🔐🔐 AUTH >>> hasCompletedOnboarding for user $keycloakId: $hasCompletedOnboarding');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => hasCompletedOnboarding
                ? MainShell(parentProfile: parentProfile)
                : const OnboardingController(),
          ),
        );
      } else {
        debugPrint('🔐🔐🔐 AUTH >>> ❌ Token invalid/expired, going to login');
        await _authService.logout();
        _navigateToLogin();
      }
    } else {
      debugPrint('🔐🔐🔐 AUTH >>> No token found, going to login');
      _navigateToLogin();
    }
  }

  void _navigateToLogin() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final mq   = MediaQuery.of(context);
    final size = mq.size;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: kAuthGradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              // ── Decorative orbs ─────────────────────────────────────────
              Positioned(
                top: -size.height * 0.07,
                right: -size.width * 0.22,
                child: _Orb(size: size.width * 0.72, alpha: 0.09),
              ),
              Positioned(
                bottom: size.height * 0.12,
                left: -size.width * 0.18,
                child: _Orb(size: size.width * 0.52, alpha: 0.07),
              ),
              Positioned(
                top: size.height * 0.38,
                right: -size.width * 0.06,
                child: _Orb(size: size.width * 0.30, alpha: 0.05),
              ),

              // ── Centre brand content ─────────────────────────────────────
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Logo mark
                    FadeTransition(
                      opacity: _logoFade,
                      child: ScaleTransition(
                        scale: _logoScale,
                        child: const _LogoMark(),
                      ),
                    ),

                    const SizedBox(height: 30),

                    // App name
                    FadeTransition(
                      opacity: _textFade,
                      child: const Text(
                        'SmartScreens',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.8,
                          height: 1.1,
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Tagline
                    FadeTransition(
                      opacity: _taglineFade,
                      child: Text(
                        'Smarter parenting, every screen.',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Colors.white.withValues(alpha: 0.62),
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Bouncing-dots loader ─────────────────────────────────────
              Positioned(
                bottom: mq.padding.bottom + 52,
                left: 0,
                right: 0,
                child: FadeTransition(
                  opacity: _taglineFade,
                  child: Center(child: _BouncingDots(ctrl: _dotsCtrl)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Logo mark ─────────────────────────────────────────────────────────────────

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Main rounded square
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.phone_android_rounded,
              color: Colors.white,
              size: 54,
            ),
          ),
          // Shield badge — bottom-right corner
          Positioned(
            bottom: -7,
            right: -7,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.20),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: AppColors.brandPurple,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Bouncing dots loading indicator ──────────────────────────────────────────

class _BouncingDots extends StatelessWidget {
  final AnimationController ctrl;
  const _BouncingDots({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(3, (i) {
          // Each dot is offset by 2π/3 in phase — produces a wave
          final phase = 2 * math.pi * ctrl.value - (i * 2 * math.pi / 3);
          final t = math.sin(phase) * 0.5 + 0.5; // 0 → 1
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Transform.translate(
              offset: Offset(0, -8 * t),
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.38 + 0.55 * t),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── Decorative orb ───────────────────────────────────────────────────────────

class _Orb extends StatelessWidget {
  final double size;
  final double alpha;
  const _Orb({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }
}
