import 'dart:io';
import 'package:flutter/foundation.dart' show kDebugMode;

/// Trusts the API gateway's self-signed TLS certificate in dev / LAN builds.
///
/// On a bare LAN IP a CA-signed certificate is impossible, so the gateway ships
/// a self-signed one. Dart's HTTP stack (used by both `package:http` and `dio`)
/// rejects self-signed certificates by default, which would block every request.
/// This override accepts them — but ONLY in debug builds, so release builds keep
/// normal certificate validation. In production the gateway would carry a real
/// CA-signed certificate and this override would never be installed.
class DevHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (cert, host, port) => true;
  }

  /// Installs the override for debug builds; a no-op in release / profile.
  static void installForDev() {
    if (kDebugMode) {
      HttpOverrides.global = DevHttpOverrides();
    }
  }
}
