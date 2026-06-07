import 'package:flutter/foundation.dart' show kIsWeb;

class AppConfig {
  // Web: Keycloak/backend run on the same machine, so use localhost directly.
  // Physical device: LAN IP is injected by run.ps1 / run.sh via --dart-define.
  // Emulator (plain `flutter run`): falls back to 192.168.1.154 (Android loopback).
  static String get keycloakBaseUrl {
    if (kIsWeb) return 'http://localhost:8080';
    return const String.fromEnvironment(
      'KEYCLOAK_BASE_URL',
      defaultValue: 'http://192.168.1.154:8080',
    );
  }

  // Backend traffic goes through the Nginx API gateway over HTTPS (:443), which
  // routes by URL prefix. Keycloak (above) stays direct on :8080: its
  // issuer/JWKS are bound to that host.
  static String get backendBaseUrl {
    if (kIsWeb) return 'https://localhost/api/core';
    return const String.fromEnvironment(
      'BACKEND_BASE_URL',
      defaultValue: 'https://192.168.1.154/api/core',
    );
  }

  static String get djangoBaseUrl {
    if (kIsWeb) return 'https://localhost/api/monitoring';
    return const String.fromEnvironment(
      'DJANGO_BASE_URL',
      defaultValue: 'https://192.168.1.154/api/monitoring',
    );
  }

  static String get storytellerBaseUrl {
    if (kIsWeb) return 'https://localhost/api/storyteller';
    return const String.fromEnvironment(
      'STORYTELLER_BASE_URL',
      defaultValue: 'https://192.168.1.154/api/storyteller',
    );
  }
}
