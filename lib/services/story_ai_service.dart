import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class StoryAiService {
  final String _baseUrl = 'http://10.0.2.2:3001';

  void _log(String message) {
    debugPrint('📖📖📖 STORY AI >>> $message');
  }

  /// Save daily config. Returns the full config object (including id) on success.
  Future<Map<String, dynamic>?> createDailyConfig({
    required String parentId,
    required String childId,
    required String activeTheme,
    required List<String> selectedSpecies,
    required int characterCount,
    required String valueFocus,
    required String ageGroup,
  }) async {
    _log('CREATE DAILY CONFIG childId=$childId');
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/config'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'parent_id': parentId,
          'child_id': childId,
          'active_theme': activeTheme,
          'selected_species': selectedSpecies,
          'character_count': characterCount,
          'value_focus': valueFocus,
          'age_group': ageGroup,
        }),
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 201 || res.statusCode == 200) {
        _log('✅ Config created');
        return jsonDecode(res.body);
      }
      _log('❌ createDailyConfig ${res.statusCode}: ${res.body}');
    } catch (e) {
      _log('❌ createDailyConfig error: $e');
    }
    return null;
  }

  /// Kick off story generation in the background. Returns { session_id, status }.
  Future<Map<String, dynamic>?> createSession({
    required String configId,
    required String childId,
    required String theme,
    required List<String> selectedSpecies,
    required int characterCount,
    required String valueFocus,
    required String ageGroup,
  }) async {
    _log('CREATE SESSION configId=$configId');
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/sessions'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'config_id': configId,
          'child_id': childId,
          'theme': theme,
          'selected_species': selectedSpecies,
          'character_count': characterCount,
          'value_focus': valueFocus,
          'age_group': ageGroup,
        }),
      ).timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201) {
        _log('✅ Session started');
        return jsonDecode(res.body);
      }
      _log('❌ createSession ${res.statusCode}: ${res.body}');
    } catch (e) {
      _log('❌ createSession error: $e');
    }
    return null;
  }

  /// Get the most recent session for a child (any status).
  Future<Map<String, dynamic>?> getLatestSession(String childId) async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/sessions/latest-by-child/$childId'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        return body['session']; // null if no session exists
      }
    } catch (e) {
      _log('❌ getLatestSession error: $e');
    }
    return null;
  }

  /// Poll session status.
  Future<Map<String, dynamic>?> getSessionStatus(String sessionId) async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/sessions/$sessionId'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (e) {
      _log('❌ getSessionStatus error: $e');
    }
    return null;
  }

  /// Fetch world state — moral lessons, child choices, plot summary.
  Future<Map<String, dynamic>?> getWorldState(String sessionId) async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/sessions/$sessionId/world-state'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (e) {
      _log('❌ getWorldState error: $e');
    }
    return null;
  }
}
