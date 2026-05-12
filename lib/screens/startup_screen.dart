import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'onboarding/onboarding_controller.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  final _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // Small delay to show splash
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;

    debugPrint("🔐🔐🔐 AUTH >>> Checking persistent login...");
    
    final isLoggedIn = await _authService.isLoggedIn();

    if (isLoggedIn) {
      debugPrint("🔐🔐🔐 AUTH >>> ✅ Found existing token, fetching profile...");
      
      // Try to fetch profile (will auto-refresh if token expired)
      final parentProfile = await _authService.fetchParentProfile();

      if (!mounted) return;

      if (parentProfile != null) {
        debugPrint("🔐🔐🔐 AUTH >>> ✅ Persistent login success!");
        
        // Check if onboarding was completed for THIS USER (from local storage)
        final prefs = await SharedPreferences.getInstance();
        final keycloakId = parentProfile['keycloakId'];
        final hasCompletedOnboarding = prefs.getBool('onboarding_completed_$keycloakId') ?? false;
        
        debugPrint("🔐🔐🔐 AUTH >>> hasCompletedOnboarding for user $keycloakId: $hasCompletedOnboarding");
        
        // Navigate to onboarding or home with profile
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => hasCompletedOnboarding
                ? HomeScreen(parentProfile: parentProfile)
                : const OnboardingController(),
          ),
        );
      } else {
        debugPrint("🔐🔐🔐 AUTH >>> ❌ Token invalid/expired, going to login");
        
        // Token is invalid, clear it and go to login
        await _authService.logout();
        _navigateToLogin();
      }
    } else {
      debugPrint("🔐🔐🔐 AUTH >>> No token found, going to login");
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepPurple,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App icon or logo
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.child_care,
                size: 60,
                color: AppColors.deepPurple,
              ),
            ),
            
            const SizedBox(height: 32),
            
            // App name
            const Text(
              'Parent Guide',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            
            const SizedBox(height: 48),
            
            // Loading indicator
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
