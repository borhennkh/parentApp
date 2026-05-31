import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../models/child_profile.dart';
import 'auth_service.dart';

/// Typed exception thrown when child creation fails.
class CreateChildException implements Exception {
  final int statusCode;
  final String message;
  const CreateChildException({required this.statusCode, required this.message});

  @override
  String toString() => 'CreateChildException($statusCode): $message';
}

/// Typed exception thrown when child update fails.
class UpdateChildException implements Exception {
  final int statusCode;
  final String message;
  const UpdateChildException({required this.statusCode, required this.message});

  @override
  String toString() => 'UpdateChildException($statusCode): $message';
}

/// Typed exception thrown when initiating a pairing session fails.
class InitiateSessionException implements Exception {
  final int statusCode;
  final String message;
  const InitiateSessionException(this.statusCode, this.message);

  @override
  String toString() => 'InitiateSessionException($statusCode): $message';
}

class ChildService {
  final _storage     = const FlutterSecureStorage();
  final _authService = AuthService();

  void _log(String message) {
    debugPrint('👶👶👶 CHILD >>> $message');
  }

  // ──────────────────────────────────────────────────────────────────────────
  // POST /parent/me/children
  // ──────────────────────────────────────────────────────────────────────────

  /// Creates a new child profile for the authenticated parent.
  ///
  /// Returns the created [ChildProfile] on success (201).
  /// Throws [CreateChildException] for 400 / 409.
  /// Throws [CreateChildException] with statusCode 401 if the token is missing
  /// or invalid.
  Future<ChildProfile> createChild({
    required String name,
    required int age,
    required String avatarId,
    bool isRetry = false,
  }) async {
    _log('═══════════════════════════════════════════');
    _log('CREATE CHILD PROFILE');
    _log('Name: $name  Age: $age  Avatar: $avatarId');
    _log('═══════════════════════════════════════════');

    final accessToken = await _storage.read(key: 'access_token');
    if (accessToken == null) {
      _log('❌ No access token found');
      throw const CreateChildException(
        statusCode: 401,
        message: 'Not authenticated. Please log in again.',
      );
    }

    final url = Uri.parse('${AppConfig.backendBaseUrl}/parent/me/children');
    _log('📤 POST $url');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({'name': name, 'age': age, 'avatarId': avatarId}),
      ).timeout(const Duration(seconds: 10));

      _log('📥 Status: ${response.statusCode}');
      _log('Response: ${response.body}');

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final child = ChildProfile.fromJson(data);
        _log('✅ Child created — id: ${child.id}');
        _log('═══════════════════════════════════════════');
        return child;
      }

      // Token expired — try to refresh once and retry
      if (response.statusCode == 401 && !isRetry) {
        _log('🔄 Token expired, attempting refresh...');
        final refreshed = await _authService.refreshAccessToken();
        if (refreshed) {
          _log('✅ Token refreshed — retrying request...');
          return createChild(
            name: name,
            age: age,
            avatarId: avatarId,
            isRetry: true,
          );
        }
        _log('❌ Token refresh failed');
      }

      final userMessage = _extractMessage(response.body, response.statusCode);
      throw CreateChildException(
        statusCode: response.statusCode,
        message: userMessage,
      );
    } on CreateChildException {
      rethrow;
    } catch (e) {
      _log('❌ Network/unexpected error: $e');
      throw CreateChildException(
        statusCode: 0,
        message: 'Network error. Check your connection and try again.',
      );
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // PATCH /parent/me/children/:childId
  // ──────────────────────────────────────────────────────────────────────────

  /// Updates an existing child profile. Only the fields you pass are sent.
  ///
  /// Returns the updated [ChildProfile] on success (200).
  /// Throws [UpdateChildException] for 400 / 404 / 409 / network errors.
  Future<ChildProfile> updateChild({
    required String childId,
    String? name,
    int?    age,
    String? avatarId,
    bool    isRetry = false,
  }) async {
    _log('═══════════════════════════════════════════');
    _log('UPDATE CHILD PROFILE');
    _log('Child: $childId  Name: $name  Age: $age  Avatar: $avatarId');
    _log('═══════════════════════════════════════════');

    final accessToken = await _storage.read(key: 'access_token');
    if (accessToken == null) {
      _log('❌ No access token found');
      throw const UpdateChildException(
        statusCode: 401,
        message: 'Not authenticated. Please log in again.',
      );
    }

    final url = Uri.parse('${AppConfig.backendBaseUrl}/parent/me/children/$childId');
    _log('📤 PATCH $url');

    final body = <String, dynamic>{};
    if (name     != null) body['name']     = name;
    if (age      != null) body['age']      = age;
    if (avatarId != null) body['avatarId'] = avatarId;

    if (body.isEmpty) {
      throw const UpdateChildException(
        statusCode: 400,
        message: 'Nothing to update.',
      );
    }

    try {
      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));

      _log('📥 Status: ${response.statusCode}');
      _log('Response: ${response.body}');

      if (response.statusCode == 200) {
        final data  = jsonDecode(response.body) as Map<String, dynamic>;
        final child = ChildProfile.fromJson(data);
        _log('✅ Child updated — id: ${child.id}');
        _log('═══════════════════════════════════════════');
        return child;
      }

      if (response.statusCode == 401 && !isRetry) {
        _log('🔄 Token expired, attempting refresh...');
        final refreshed = await _authService.refreshAccessToken();
        if (refreshed) {
          _log('✅ Token refreshed — retrying request...');
          return updateChild(
            childId:  childId,
            name:     name,
            age:      age,
            avatarId: avatarId,
            isRetry:  true,
          );
        }
        _log('❌ Token refresh failed');
      }

      final userMessage = _extractMessage(response.body, response.statusCode);
      throw UpdateChildException(
        statusCode: response.statusCode,
        message:    userMessage,
      );
    } on UpdateChildException {
      rethrow;
    } catch (e) {
      _log('❌ Network/unexpected error: $e');
      throw const UpdateChildException(
        statusCode: 0,
        message: 'Network error. Check your connection and try again.',
      );
    }
  }

  /// POST /parent/me/children/:childId/pairing-session
  /// Creates (or replaces) the pending pairing session for this child.
  /// Returns the server-generated 6-digit code and real expiry timestamp.
  Future<PairingSessionResponse> initiateSession(
    String childId, {
    bool isRetry = false,
  }) async {
    final accessToken = await _storage.read(key: 'access_token');
    final response = await http.post(
      Uri.parse('${AppConfig.backendBaseUrl}/parent/me/children/$childId/pairing-session'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
    );

    if (response.statusCode == 201) {
      return PairingSessionResponse.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    if (response.statusCode == 401 && !isRetry) {
      final refreshed = await _authService.refreshAccessToken();
      if (refreshed) return initiateSession(childId, isRetry: true);
    }

    if (response.statusCode == 503) {
      throw const InitiateSessionException(
        503,
        'Server is busy generating a code. Please try again.',
      );
    }

    throw Exception(
      'Failed to initiate pairing session (${response.statusCode})',
    );
  }

  /// GET /parent/me/children/:childId/pairing-status
  /// Returns current child status and most recent pairing session state.
  Future<PairingStatusResponse> getPairingStatus(
    String childId, {
    bool isRetry = false,
  }) async {
    final accessToken = await _storage.read(key: 'access_token');
    final response = await http.get(
      Uri.parse('${AppConfig.backendBaseUrl}/parent/me/children/$childId/pairing-status'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode == 200) {
      return PairingStatusResponse.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    if (response.statusCode == 401 && !isRetry) {
      final refreshed = await _authService.refreshAccessToken();
      if (refreshed) return getPairingStatus(childId, isRetry: true);
    }

    throw Exception(
      'Failed to get pairing status (${response.statusCode})',
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Helpers
  // ──────────────────────────────────────────────────────────────────────────

  String _extractMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final msg = decoded['message'];
        if (msg is List && msg.isNotEmpty) return msg.first as String;
        if (msg is String) return msg;
      }
    } catch (_) {}
    return switch (statusCode) {
      400 => 'Invalid data. Please check the form and try again.',
      401 => 'Session expired. Please log in again.',
      409 => 'A child with that name already exists.',
      _ => 'Something went wrong (status $statusCode). Please try again.',
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Response models
// ─────────────────────────────────────────────────────────────────────────────

class PairingSessionResponse {
  final String sessionId;
  final String code;
  final DateTime expiresAt;

  const PairingSessionResponse({
    required this.sessionId,
    required this.code,
    required this.expiresAt,
  });

  factory PairingSessionResponse.fromJson(Map<String, dynamic> json) {
    return PairingSessionResponse(
      sessionId: json['sessionId'] as String,
      code: json['code'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String).toLocal(),
    );
  }
}

class PairingStatusResponse {
  final String childStatus;
  final String? sessionStatus;
  final DateTime? sessionExpiresAt;

  PairingStatusResponse({
    required this.childStatus,
    this.sessionStatus,
    this.sessionExpiresAt,
  });

  bool get isPairingComplete =>
      childStatus == 'active' || sessionStatus == 'completed';
  bool get isSessionExpired => sessionStatus == 'expired';

  factory PairingStatusResponse.fromJson(Map<String, dynamic> json) {
    final session = json['pairingSession'] as Map<String, dynamic>?;
    return PairingStatusResponse(
      childStatus:      json['childStatus'] as String,
      sessionStatus:    session?['status'] as String?,
      sessionExpiresAt: session != null
          ? DateTime.parse(session['expiresAt'] as String).toLocal()
          : null,
    );
  }
}
