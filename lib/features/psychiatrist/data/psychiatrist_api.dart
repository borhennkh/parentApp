// Psychiatrist HTTP client.

import 'package:dio/dio.dart';

import '../../../config/app_config.dart';
import '../models/psychiatrist_models.dart';

class PsychiatristApi {
  PsychiatristApi() : _dio = Dio(BaseOptions(
          baseUrl: AppConfig.djangoBaseUrl.endsWith('/') ? AppConfig.djangoBaseUrl : '${AppConfig.djangoBaseUrl}/',
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 30),
          contentType: Headers.jsonContentType,
          validateStatus: (s) => s != null && s < 500,
        ));

  final Dio _dio;

  Future<WellbeingStatus> statusForChild(String childId) async {
    final r = await _dio.get('v2/psychiatrist/status/$childId');
    if (r.statusCode == 200 && r.data is Map) {
      return WellbeingStatus.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return WellbeingStatus.empty;
  }

  Future<List<MoodPoint>> moodHistory(String childId, {int days = 30}) async {
    final r = await _dio.get('v2/psychiatrist/mood/$childId',
        queryParameters: {'days': days});
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => MoodPoint.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  Future<String> ask(String childId, String question) async {
    final r = await _dio.post('v2/psychiatrist/ask',
        data: {'child_id': childId, 'question': question});
    if (r.statusCode == 200 && r.data is Map) {
      return ((r.data as Map)['answer'] ?? '') as String;
    }
    return 'Sorry, I couldn\'t answer that right now.';
  }

  Future<List<PsychiatristReport>> reportsForParent(String parentId) async {
    final r = await _dio.get('v2/psychiatrist/reports/parent/$parentId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => PsychiatristReport.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  Future<List<PsychiatristWarning>> warningsForParent(String parentId, {bool onlyOpen = true}) async {
    final r = await _dio.get(
      'v2/psychiatrist/warnings/parent/$parentId',
      queryParameters: {'only_open': onlyOpen ? 'true' : 'false'},
    );
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => PsychiatristWarning.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  Future<void> acknowledge(String warningId) async {
    await _dio.post('v2/psychiatrist/warnings/$warningId/ack');
  }

  Future<void> markReportSeen(String reportId) async {
    await _dio.post('v2/psychiatrist/reports/$reportId/seen');
  }

  Future<PsychiatristReport?> generateNow({required String childId, int lookbackDays = 7}) async {
    final r = await _dio.post('v2/psychiatrist/reports/generate',
        data: {'child_id': childId, 'lookback_days': lookbackDays});
    if (r.statusCode == 201 && r.data is Map) {
      return PsychiatristReport.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  Future<int> scanNow(String childId) async {
    final r = await _dio.post('v2/psychiatrist/warnings/scan',
        data: {'child_id': childId});
    if (r.statusCode == 200 && r.data is Map) {
      return ((r.data as Map)['created'] ?? 0) as int;
    }
    return 0;
  }
}

