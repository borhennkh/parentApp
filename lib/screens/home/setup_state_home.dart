import 'package:flutter/material.dart';

/// No-device-connected state for the home screen.
/// Modern, spacious, guided setup — not a broken dashboard.
class SetupStateHome extends StatefulWidget {
  final Map<String, dynamic> parentProfile;
  final VoidCallback onAddDevice;
  final VoidCallback onDeviceSwitcherTap;

  const SetupStateHome({
    super.key,
    required this.parentProfile,
    required this.onAddDevice,
    required this.onDeviceSwitcherTap,
  });

  @override
  State<SetupStateHome> createState() => _SetupStateHomeState();
}

class _SetupStateHomeState extends State<SetupStateHome>
    with TickerProviderStateMixin {
  late final AnimationController _heroController;
  late final List<AnimationController> _stepControllers;
  late final Animation<double> _heroFade;
  late final Animation<Offset> _heroSlide;

  static const _stepCount = 3;

  @override
  void initState() {
    super.initState();

    // Hero animation
    _heroController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _heroFade = CurvedAnimation(parent: _heroController, curve: Curves.easeOut);
    _heroSlide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _heroController, curve: Curves.easeOut));

    // Per-step staggered animations
    _stepControllers = List.generate(_stepCount, (i) {
      return AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
      );
    });

    // Kick off
    _heroController.forward();
    for (int i = 0; i < _stepCount; i++) {
      Future.delayed(Duration(milliseconds: 350 + i * 100), () {
        if (mounted) _stepControllers[i].forward();
      });
    }
  }

  @override
  void dispose() {
    _heroController.dispose();
    for (final c in _stepControllers) {
      c.dispose();
    }
    super.dispose();
  }

  // ───────────────────── BUILD ─────────────────────

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            _buildTopBar(),
            const SizedBox(height: 28),
            _buildHeroCard(),
            const SizedBox(height: 36),
            _buildSetupProgress(),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  // ───────────────────── TOP BAR ─────────────────────

  Widget _buildTopBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Brand
        const Text(
          'SmartScreens',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Color(0xFF2D1B69),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        // Device switcher row (tappable)
        GestureDetector(
          onTap: widget.onDeviceSwitcherTap,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No device connected',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF8A8AA3),
                  letterSpacing: 0.1,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: const Color(0xFF8A8AA3),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────── HERO CARD ─────────────────────

  Widget _buildHeroCard() {
    return SlideTransition(
      position: _heroSlide,
      child: FadeTransition(
        opacity: _heroFade,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF8B6FF8), // softer purple
                Color(0xFF6651D8), // soft indigo
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7A5AF8).withOpacity(0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Decorative icon
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.devices_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),

              const SizedBox(height: 20),

              // Title
              const Text(
                'Connect your child\'s\ndevice',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.28,
                ),
              ),

              const SizedBox(height: 10),

              // Subtitle
              Text(
                'Link your child\'s phone to start monitoring screen time, location, and app activity.',
                style: TextStyle(
                  fontSize: 14.5,
                  color: Colors.white.withOpacity(0.85),
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 22),

              // Primary CTA
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: widget.onAddDevice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF7A5AF8),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'Add Device',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Secondary link
              Center(
                child: GestureDetector(
                  onTap: () {
                    // TODO: navigate to how-it-works
                  },
                  child: Text(
                    'How it works \u2192',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.70),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────── SETUP PROGRESS ─────────────────────

  Widget _buildSetupProgress() {
    final steps = [
      _StepData(
        icon: Icons.phone_android_rounded,
        text: 'Install SmartScreens on your child\'s phone',
      ),
      _StepData(
        icon: Icons.qr_code_rounded,
        text: 'Enter the pairing code',
      ),
      _StepData(
        icon: Icons.timer_outlined,
        text: 'Start managing screen time',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Getting Started',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D1B69),
          ),
        ),
        const SizedBox(height: 20),
        ...List.generate(steps.length, (i) {
          final fade = CurvedAnimation(
            parent: _stepControllers[i],
            curve: Curves.easeOut,
          );
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.12),
            end: Offset.zero,
          ).animate(fade);

          return Padding(
            padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 18 : 0),
            child: SlideTransition(
              position: slide,
              child: FadeTransition(
                opacity: fade,
                child: _buildStepRow(step: steps[i]),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStepRow({required _StepData step}) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF7A5AF8).withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(
            step.icon,
            color: const Color(0xFF8B6FF8),
            size: 18,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            step.text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.grey[600],
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _StepData {
  final IconData icon;
  final String text;
  _StepData({required this.icon, required this.text});
}
