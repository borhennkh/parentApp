import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

class StoryAiService {
  final String _baseUrl = AppConfig.storytellerBaseUrl;

  void _log(String message) {
    debugPrint('📖📖📖 STORY AI >>> $message');
  }

  /// Load all config options (worlds, tones, values, characters, moods) from the backend.
  Future<Map<String, dynamic>?> fetchConfigOptions() async {
    _log('FETCH CONFIG OPTIONS');
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/config-options'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body);
      _log('❌ fetchConfigOptions ${res.statusCode}: ${res.body}');
    } catch (e) {
      _log('❌ fetchConfigOptions error: $e');
    }
    return null;
  }

  /// Save daily config. Returns the full config object (including id) on success.
  Future<Map<String, dynamic>?> createDailyConfig({
    required String parentId,
    required String childId,
    required String storyWorld,
    required String narrativeTone,
    required List<String> selectedCharacters,
    required String valueFocus,
    required String storyMood,
    required int characterCount,
    required String ageGroup,
  }) async {
    _log('CREATE DAILY CONFIG childId=$childId world=$storyWorld tone=$narrativeTone');
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/config'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'parent_id': parentId,
          'child_id': childId,
          'story_world': storyWorld,
          'narrative_tone': narrativeTone,
          'selected_characters': selectedCharacters,
          'value_focus': valueFocus,
          'story_mood': storyMood,
          'character_count': characterCount,
          'age_group': ageGroup,
          // Legacy fields for backward compat
          'active_theme': narrativeTone,
          'selected_species': selectedCharacters,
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
    required String storyWorld,
    required String narrativeTone,
    required List<String> selectedCharacters,
    required String valueFocus,
    required String storyMood,
    required int characterCount,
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
          'story_world': storyWorld,
          'narrative_tone': narrativeTone,
          'selected_characters': selectedCharacters,
          'value_focus': valueFocus,
          'story_mood': storyMood,
          'character_count': characterCount,
          'age_group': ageGroup,
          // Legacy fields for backward compat
          'theme': '$storyWorld — $narrativeTone',
          'selected_species': selectedCharacters,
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
