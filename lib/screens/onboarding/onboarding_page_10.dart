import 'package:flutter/material.dart';


class OnboardingPage10 extends StatefulWidget {
  final VoidCallback onNext;
  final Function(String key, dynamic value)? onUpdateResponse;
  final Map<String, dynamic>? currentResponses;

  const OnboardingPage10({
    super.key,
    required this.onNext,
    this.onUpdateResponse,
    this.currentResponses,
  });

  @override
  State<OnboardingPage10> createState() => _OnboardingPage10State();
}

class _OnboardingPage10State extends State<OnboardingPage10> with TickerProviderStateMixin {
  late AnimationController _imageController;
  late AnimationController _textController;
  late AnimationController _buttonController;
  late Animation<double> _imageFade;
  late Animation<Offset> _textOffset;
  late Animation<double> _textFade;
  late Animation<Offset> _buttonOffset;
  late Animation<double> _buttonFade;

  @override
  void initState() {
    super.initState();
    _imageController = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _textController = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _buttonController = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _imageFade = CurvedAnimation(parent: _imageController, curve: Curves.easeIn);
    _textOffset = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(CurvedAnimation(parent: _textController, curve: Curves.easeOut));
    _textFade = CurvedAnimation(parent: _textController, curve: Curves.easeIn);
    _buttonOffset = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(CurvedAnimation(parent: _buttonController, curve: Curves.easeOut));
    _buttonFade = CurvedAnimation(parent: _buttonController, curve: Curves.easeIn);
    _imageController.forward();
    Future.delayed(const Duration(milliseconds: 350), () => _textController.forward());
    Future.delayed(const Duration(milliseconds: 650), () => _buttonController.forward());
  }

  @override
  void dispose() {
    _imageController.dispose();
    _textController.dispose();
    _buttonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    return Container(
      color: const Color(0xFFF6F5FA),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              // ...top bar handled by controller (progress bar 100%)...
              const SizedBox(height: 32),
              // Illustration
              FadeTransition(
                opacity: _imageFade,
                child: SizedBox(
                  height: screenHeight * 0.36,
                  child: Center(
                    child: Image.asset(
                      'assets/icons/unboardingscreen10.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              // Title and subtitle
              SlideTransition(
                position: _textOffset,
                child: FadeTransition(
                  opacity: _textFade,
                  child: Column(
                    children: [
                      const Text(
                        "You're all set.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3F3D56),
                          height: 1.32,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'SmartScreens is ready to help you build healthier digital habits with clarity, balance, and confidence.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF6E6E8D),
                            height: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'You can adjust everything anytime in settings.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF6E6E8D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // Button
              SlideTransition(
                position: _buttonOffset,
                child: FadeTransition(
                  opacity: _buttonFade,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: widget.onNext,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7A5AF8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 2,
                        ),
                        child: const Text(
                          'Start Using SmartScreens',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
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
}
