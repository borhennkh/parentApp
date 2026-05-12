import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth_service.dart';
import 'onboarding_page_1.dart';
import 'onboarding_page_10.dart';
import 'models/onboarding_data.dart';
import 'widgets/selection_question_screen.dart';
import 'widgets/info_screen.dart';
import '../home_screen.dart';

class OnboardingController extends StatefulWidget {
  const OnboardingController({super.key});

  @override
  State<OnboardingController> createState() => _OnboardingControllerState();
}

class _OnboardingControllerState extends State<OnboardingController> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final int _totalPages = 10;

  // Store responses from all pages
  final Map<String, dynamic> _responses = {};

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _skipToEnd() {
    _completeOnboarding();
  }

  void _updateResponse(String key, dynamic value) {
    setState(() {
      _responses[key] = value;
    });
  }

  Future<void> _completeOnboarding() async {
    try {
      final authService = AuthService();

      // 1. Persist completion to the backend (PATCH /parent/me/onboarding)
      await authService.completeOnboarding();

      // 2. Fetch profile to get keycloakId (injected from JWT by auth_service)
      final profile = await authService.fetchParentProfile();

      if (profile == null) {
        throw Exception('Failed to fetch parent profile');
      }

      // 3. Also store locally for fast offline routing
      final keycloakId = profile['keycloakId'] as String? ?? '';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_completed_$keycloakId', true);

      // Optional: Send responses to backend if needed
      // await AuthService().saveOnboardingResponses(_responses);

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => HomeScreen(parentProfile: profile)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error completing onboarding: $e')),
        );
      }
    }
  }

  /// Dynamically builds all onboarding pages based on data model
  List<Widget> _buildPages() {
    final List<Widget> pages = [];

    // Page 1 (unique - multi-select goals)
    pages.add(
      OnboardingPage1(
        onNext: _nextPage,
        onUpdateResponse: _updateResponse,
        currentResponses: _responses,
      ),
    );

    // Pages 2-9 (data-driven from OnboardingData)
    for (final screenData in OnboardingData.screens) {
      if (screenData.type == OnboardingScreenType.info) {
        pages.add(
          InfoScreen(
            data: screenData,
            onNext: _nextPage,
          ),
        );
      } else if (screenData.type == OnboardingScreenType.selection) {
        pages.add(
          SelectionQuestionScreen(
            data: screenData,
            onNext: _nextPage,
            onUpdateResponse: _updateResponse,
            currentResponses: _responses,
          ),
        );
      }
    }

    // Page 10 (unique - final completion screen)
    pages.add(
      OnboardingPage10(
        onNext: _nextPage,
        onUpdateResponse: _updateResponse,
        currentResponses: _responses,
      ),
    );

    return pages;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEEEDF2),
      body: SafeArea(
        child: Column(
          children: [
            // Progress indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  // Back button (hidden on first page)
                  if (_currentPage > 0)
                    IconButton(
                      onPressed: _previousPage,
                      icon: const Icon(Icons.arrow_back, color: Color(0xFF6B4EFF)),
                    )
                  else
                    const SizedBox(width: 48),
                  
                  // Progress bar
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: (_currentPage + 1) / _totalPages,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF6B4EFF),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  // Skip button
                  TextButton(
                    onPressed: _skipToEnd,
                    child: const Text(
                      'Skip',
                      style: TextStyle(
                        color: Color(0xFF6B4EFF),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(), // Disable swipe, only navigate via buttons
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                children: _buildPages(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
