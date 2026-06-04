import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'config/dev_http_overrides.dart';
import 'theme/app_theme.dart';
import 'screens/startup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Trust the gateway's self-signed cert in debug builds (see class doc).
  DevHttpOverrides.installForDev();

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  
  runApp(const ParentGuideApp());
}

class ParentGuideApp extends StatelessWidget {
  const ParentGuideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parent Guide',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const StartupScreen(),
    );
  }
}
