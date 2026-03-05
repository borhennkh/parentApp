import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/onboarding_data.dart';

/// Reusable template for info/presentation screens (pages 2, 4, 6, 8)
class InfoScreen extends StatefulWidget {
  final OnboardingScreenData data;
  final VoidCallback onNext;

  const InfoScreen({
    super.key,
    required this.data,
    required this.onNext,
  });

  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeInAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeInAnim = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isSvg = widget.data.imagePath?.endsWith('.svg') ?? false;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 16),

          // Illustration
          FadeTransition(
            opacity: _fadeInAnim,
            child: SizedBox(
              height: _getImageHeight(screenHeight),
              child: Center(
                child: isSvg
                    ? SvgPicture.asset(
                        widget.data.imagePath!,
                        fit: BoxFit.contain,
                        placeholderBuilder: (context) => Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Icon(Icons.image,
                                size: 64, color: Colors.grey),
                          ),
                        ),
                      )
                    : Image.asset(
                        widget.data.imagePath!,
                        fit: BoxFit.contain,
                      ),
              ),
            ),
          ),

          SizedBox(height: widget.data.pageNumber == 2 ? 20 : 32),

          // Title
          Text(
            widget.data.title ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: widget.data.pageNumber == 2 ? 24 : 23,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF3F3D56),
              height: 1.35,
            ),
          ),

          const SizedBox(height: 12),

          // Subtitle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              widget.data.subtitle ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: widget.data.pageNumber == 2
                    ? FontWeight.w500
                    : FontWeight.normal,
                color: widget.data.pageNumber == 2
                    ? Colors.grey[600]
                    : const Color(0xFF6E6E8D),
                height: 1.5,
              ),
            ),
          ),

          SizedBox(
              height: widget.data.pageNumber == 2 ? 20 : 24),

          // Bullet Points
          if (widget.data.bulletPoints != null)
            Column(
              children: widget.data.bulletPoints!
                  .map((point) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildBulletPoint(point),
                      ))
                  .toList(),
            ),

          const Spacer(),

          // Continue Button
          Padding(
            padding: EdgeInsets.only(
                bottom: widget.data.pageNumber == 2 ? 20 : 24),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: widget.onNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7A5AF8),
                  foregroundColor: Colors.white,
                  elevation: widget.data.pageNumber == 2 ? 0 : 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _getImageHeight(double screenHeight) {
    switch (widget.data.pageNumber) {
      case 2:
        return screenHeight * 0.28;
      case 4:
        return screenHeight * 0.35;
      case 6:
        return screenHeight * 0.36;
      case 8:
        return screenHeight * 0.30;
      default:
        return screenHeight * 0.30;
    }
  }

  Widget _buildBulletPoint(String text) {
    return Row(
      children: [
        Container(
          width: widget.data.pageNumber == 2 ? 24 : 20,
          height: widget.data.pageNumber == 2 ? 24 : 20,
          decoration: const BoxDecoration(
            color: Color(0xFF7A5AF8),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check,
            color: Colors.white,
            size: widget.data.pageNumber == 2 ? 16 : 14,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: widget.data.pageNumber == 2 ? 15 : 14,
              fontWeight: widget.data.pageNumber == 2
                  ? FontWeight.w500
                  : FontWeight.normal,
              color: widget.data.pageNumber == 2
                  ? Colors.grey[700]
                  : const Color(0xFF3F3D56),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
