import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'auth_service.dart';

class StoryAiService {
  final _authService = AuthService();
  // Assume the AI microservice runs on port 3001 locally or through the proxy
  // We'll use 10.0.2.2 for Android emulator connecting to localhost
  final String _baseUrl = 'http://10.0.2.2:3001';

  void _log(String message) {
    debugPrint('📖📖📖 STORY AI >>> $message');
  }

  /// Create a parent daily config
  Future<bool> createDailyConfig({
    required String parentId,
    required String childId,
    required String activeTheme,
    required List<String> selectedSpecies,
    required int characterCount,
    required String valueFocus,
  }) async {
    _log('CREATE DAILY CONFIG. childId: $childId');

    final url = Uri.parse('$_baseUrl/config');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'parent_id': parentId,
          'child_id': childId,
          'active_theme': activeTheme,
          'selected_species': selectedSpecies,
          'character_count': characterCount,
          'value_focus': valueFocus,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        _log('✅ Config created successfully');
        return true;
      } else {
        _log('❌ Failed to create config: ${response.body}');
        return false;
      }
    } catch (e) {
      _log('❌ Network error: $e');
      return false;
    }
  }
}
