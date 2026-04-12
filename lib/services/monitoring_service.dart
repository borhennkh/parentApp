import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// Django monitoring API (devices, commands, reports). Separate from Nest/Keycloak core API.
class MonitoringService {
  MonitoringService({String? djangoBaseUrl})
      : _base = _trimTrailingSlash(djangoBaseUrl ?? AppConfig.djangoBaseUrl);

  final String _base;

  static String _trimTrailingSlash(String s) {
    if (s.endsWith('/')) {
      return s.substring(0, s.length - 1);
    }
    return s;
  }

  Uri _uri(String path) {
    final p = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_base$p');
  }

  /// GET /start/devices/{parentId} — [parentId] is the core API parent UUID (`ParentProfile.id`).
  Future<List<DjangoDevice>> fetchDevices(String parentId) async {
    final res = await http.get(_uri('/start/devices/$parentId'));
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.fetchDevices ${res.statusCode} ${res.body}');
      return [];
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    return list
        .map((e) => DjangoDevice.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> createCommand({
    required String deviceId,
    required String type,
    required String packageName,
    required String appName,
  }) async {
    final res = await http.post(
      _uri('/commands/create'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'device_id': deviceId,
        'type': type,
        'package_name': packageName,
        'app_name': appName,
      }),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.createCommand ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  Future<List<BlockedAppEntry>> fetchBlockedApps(String deviceId) async {
    final u = _uri('/commands/blocked').replace(queryParameters: {'device_id': deviceId});
    final res = await http.get(u);
    if (res.statusCode != 200) return [];
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = map['blocked_apps'] as List<dynamic>? ?? [];
    return raw
        .map((e) => BlockedAppEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DailyReportsPayload?> fetchDailyReports(String deviceId, {int days = 7}) async {
    final u = _uri('/reports/daily/$deviceId').replace(
      queryParameters: {'days': '$days'},
    );
    final res = await http.get(u);
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.fetchDailyReports ${res.statusCode} ${res.body}');
      return null;
    }
    return DailyReportsPayload.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<BlockedAttemptsPayload?> fetchBlockedAttempts(String deviceId, {int days = 7}) async {
    final u = _uri('/reports/blocked-attempts/$deviceId').replace(
      queryParameters: {'days': '$days'},
    );
    final res = await http.get(u);
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.fetchBlockedAttempts ${res.statusCode} ${res.body}');
      return null;
    }
    return BlockedAttemptsPayload.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }
}

class DjangoDevice {
  final String id;
  final String deviceId;
  final String? childName;
  final String parentId;
  final bool isActive;
  final bool isOnline;
  final String? deviceModel;
  final String? createdAt;
  final String? lastSeen;

  DjangoDevice({
    required this.id,
    required this.deviceId,
    this.childName,
    required this.parentId,
    required this.isActive,
    required this.isOnline,
    this.deviceModel,
    this.createdAt,
    this.lastSeen,
  });

  factory DjangoDevice.fromJson(Map<String, dynamic> json) {
    return DjangoDevice(
      id: json['id'] as String,
      deviceId: json['device_id'] as String,
      childName: json['child_name'] as String?,
      parentId: json['parent_id'] as String,
      isActive: json['is_active'] as bool? ?? true,
      isOnline: json['is_online'] as bool? ?? false,
      deviceModel: json['device_model'] as String?,
      createdAt: json['created_at'] as String?,
      lastSeen: json['last_seen'] as String?,
    );
  }
}

class BlockedAppEntry {
  final String packageName;
  final String appName;
  final String? blockedAt;

  BlockedAppEntry({
    required this.packageName,
    required this.appName,
    this.blockedAt,
  });

  factory BlockedAppEntry.fromJson(Map<String, dynamic> json) {
    return BlockedAppEntry(
      packageName: json['package_name'] as String,
      appName: json['app_name'] as String? ?? json['package_name'] as String,
      blockedAt: json['blocked_at'] as String?,
    );
  }
}

class DailyReportsPayload {
  final List<DailyReportRow> reports;

  DailyReportsPayload({required this.reports});

  factory DailyReportsPayload.fromJson(Map<String, dynamic> json) {
    final raw = json['reports'] as List<dynamic>? ?? [];
    return DailyReportsPayload(
      reports: raw
          .map((e) => DailyReportRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DailyReportRow {
  final String date;
  final int totalScreenTime;
  final List<Map<String, dynamic>> mostUsedApps;
  final int blockedAttempts;

  DailyReportRow({
    required this.date,
    required this.totalScreenTime,
    required this.mostUsedApps,
    required this.blockedAttempts,
  });

  factory DailyReportRow.fromJson(Map<String, dynamic> json) {
    final apps = json['most_used_apps'] as List<dynamic>? ?? [];
    return DailyReportRow(
      date: json['date'] as String,
      totalScreenTime: (json['total_screen_time'] as num?)?.toInt() ?? 0,
      mostUsedApps: apps.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      blockedAttempts: (json['blocked_attempts'] as num?)?.toInt() ?? 0,
    );
  }
}

class BlockedAttemptsPayload {
  final List<BlockedAttemptRow> attempts;

  BlockedAttemptsPayload({required this.attempts});

  factory BlockedAttemptsPayload.fromJson(Map<String, dynamic> json) {
    final raw = json['attempts'] as List<dynamic>? ?? [];
    return BlockedAttemptsPayload(
      attempts: raw
          .map((e) => BlockedAttemptRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class BlockedAttemptRow {
  final String packageName;
  final String appName;
  final int timestamp;
  final String reason;

  BlockedAttemptRow({
    required this.packageName,
    required this.appName,
    required this.timestamp,
    required this.reason,
  });

  factory BlockedAttemptRow.fromJson(Map<String, dynamic> json) {
    return BlockedAttemptRow(
      packageName: json['package_name'] as String,
      appName: json['app_name'] as String? ?? json['package_name'] as String,
      timestamp: (json['timestamp'] as num).toInt(),
      reason: json['reason'] as String? ?? '',
    );
  }
}
