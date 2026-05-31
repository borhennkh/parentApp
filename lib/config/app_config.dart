import 'package:flutter/foundation.dart' show kIsWeb;

class AppConfig {
  // Web: Keycloak/backend run on the same machine, so use localhost directly.
  // Physical device: LAN IP is injected by run.ps1 / run.sh via --dart-define.
  // Emulator (plain `flutter run`): falls back to 10.0.2.2 (Android loopback).
  static String get keycloakBaseUrl {
    if (kIsWeb) return 'http://localhost:8080';
    return const String.fromEnvironment(
      'KEYCLOAK_BASE_URL',
      defaultValue: 'http://10.0.2.2:8080',
    );
  }

  static String get backendBaseUrl {
    if (kIsWeb) return 'http://localhost:3000';
    return const String.fromEnvironment(
      'BACKEND_BASE_URL',
      defaultValue: 'http://10.0.2.2:3000',
    );
  }

  static String get djangoBaseUrl {
    if (kIsWeb) return 'http://localhost:8001/api';
    return const String.fromEnvironment(
      'DJANGO_BASE_URL',
      defaultValue: 'http://10.0.2.2:8001/api',
    );
  }

  static String get storytellerBaseUrl {
    if (kIsWeb) return 'http://localhost:3001';
    return const String.fromEnvironment(
      'STORYTELLER_BASE_URL',
      defaultValue: 'http://10.0.2.2:3001',
    );
  }
}
