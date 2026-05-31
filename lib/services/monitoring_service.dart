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
    String? reason,
  }) async {
    final body = <String, dynamic>{
      'device_id': deviceId,
      'type': type,
      'package_name': packageName,
      'app_name': appName,
    };
    // Reason is only meaningful on BLOCK; backend ignores it on UNBLOCK but we
    // omit it here to keep request bodies tidy in logs.
    if (type == 'BLOCK' && reason != null && reason.isNotEmpty) {
      body['reason'] = reason;
    }
    final res = await http.post(
      _uri('/commands/create'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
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

  Future<List<InstalledApp>> fetchInstalledApps(String deviceId) async {
    final res = await http.get(_uri('/start/apps/$deviceId'));
    if (res.statusCode != 200) return [];
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = map['apps'] as List<dynamic>? ?? [];
    return raw
        .map((e) => InstalledApp.fromJson(e as Map<String, dynamic>))
        .toList();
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

  Future<TodaySummaryPayload?> fetchTodaySummary(String deviceId) async {
    // Cache-bust query param + no-store headers defeat any intermediate cache
    // or http stack memoization (seen on some Android HttpUrlConnection setups
    // after backgrounding).
    final u = _uri('/reports/today-summary/$deviceId').replace(
      queryParameters: {'_': DateTime.now().millisecondsSinceEpoch.toString()},
    );
    final res = await http.get(u, headers: const {
      'Cache-Control': 'no-cache',
      'Pragma': 'no-cache',
    });
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.fetchTodaySummary ${res.statusCode} ${res.body}');
      return null;
    }
    return TodaySummaryPayload.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Send an immediate lock command to the child device. Returns true if the
  /// backend accepted the request (command is deduped server-side).
  Future<bool> lockDevice(String deviceId) async {
    final res = await http.post(
      _uri('/commands/lock'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId}),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.lockDevice ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  /// Ask the device agent to re-upload usage *right now* (rather than waiting
  /// up to 15 minutes for its next scheduled upload). Returns true if the
  /// backend accepted the request.
  Future<bool> requestSync(String deviceId) async {
    final res = await http.post(
      _uri('/commands/sync'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId}),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.requestSync ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  Future<AppUsageDetailPayload?> fetchAppUsageDetail(String deviceId) async {
    final res = await http.get(_uri('/reports/app-usage-detail/$deviceId'));
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.fetchAppUsageDetail ${res.statusCode} ${res.body}');
      return null;
    }
    return AppUsageDetailPayload.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Create or update a per-app usage limit. At least one of [dailyMinutes],
  /// [allowedStartHour], or [allowedEndHour] should be non-null — the
  /// backend will silently clear the row otherwise.
  Future<bool> upsertLimit({
    required String deviceId,
    required String packageName,
    required String appName,
    int? dailyMinutes,
    int? allowedStartHour,
    int? allowedEndHour,
  }) async {
    final body = <String, dynamic>{
      'device_id': deviceId,
      'package_name': packageName,
      'app_name': appName,
    };
    if (dailyMinutes != null) body['daily_minutes'] = dailyMinutes;
    if (allowedStartHour != null) body['allowed_start_hour'] = allowedStartHour;
    if (allowedEndHour != null) body['allowed_end_hour'] = allowedEndHour;

    final res = await http.post(
      _uri('/commands/limits/upsert'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.upsertLimit ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  Future<bool> clearLimit({
    required String deviceId,
    required String packageName,
  }) async {
    final res = await http.post(
      _uri('/commands/limits/clear'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'device_id': deviceId,
        'package_name': packageName,
      }),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.clearLimit ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  // ── Routines (Layer 3) ────────────────────────────────────────────────

  Future<List<Routine>> fetchRoutines(String deviceId) async {
    final res = await http.get(_uri('/commands/routines/$deviceId'));
    if (res.statusCode != 200) return [];
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = map['routines'] as List<dynamic>? ?? [];
    return raw.map((e) => Routine.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Routine?> upsertRoutine({
    required String deviceId,
    required String name,
    required List<Map<String, dynamic>> rules,
    String? routineId,
  }) async {
    final body = <String, dynamic>{
      'device_id': deviceId,
      'name': name,
      'rules': rules,
    };
    if (routineId != null) body['id'] = routineId;
    final res = await http.post(
      _uri('/commands/routines/upsert'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.upsertRoutine ${res.statusCode} ${res.body}');
      return null;
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final r = json['routine'] as Map<String, dynamic>?;
    return r == null ? null : Routine.fromJson(r);
  }

  Future<bool> deleteRoutine({
    required String deviceId,
    required String routineId,
  }) async {
    final res = await http.post(
      _uri('/commands/routines/delete'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId, 'id': routineId}),
    );
    return res.statusCode == 200;
  }

  Future<bool> applyRoutine({
    required String deviceId,
    required String routineId,
  }) async {
    final res = await http.post(
      _uri('/commands/routines/apply'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId, 'id': routineId}),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.applyRoutine ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  /// Apply an ad-hoc rule list directly without a saved routine. Empty [rules]
  /// resets every app to Allowed (full-state semantics on the server).
  Future<bool> applyRules({
    required String deviceId,
    required List<Map<String, dynamic>> rules,
  }) async {
    final res = await http.post(
      _uri('/commands/rules/apply'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId, 'rules': rules}),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.applyRules ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }

  // ── Device Schedule (global daily cap + active hours) ─────────────────────

  Future<DeviceSchedule?> fetchDeviceSchedule(String deviceId) async {
    final res = await http.get(_uri('/commands/schedule/$deviceId'));
    if (res.statusCode != 200) return null;
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = map['schedule'] as Map<String, dynamic>?;
    return raw == null ? null : DeviceSchedule.fromJson(raw);
  }

  Future<DeviceSchedule?> upsertDeviceSchedule({
    required String deviceId,
    int? dailyMinutes,
    int? allowedStartHour,
    int? allowedEndHour,
    String appliesTo = 'all',
  }) async {
    final body = <String, dynamic>{
      'device_id':  deviceId,
      'applies_to': appliesTo,
    };
    if (dailyMinutes != null)     body['daily_minutes']       = dailyMinutes;
    if (allowedStartHour != null) body['allowed_start_hour']  = allowedStartHour;
    if (allowedEndHour != null)   body['allowed_end_hour']    = allowedEndHour;

    final res = await http.post(
      _uri('/commands/schedule/upsert'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.upsertDeviceSchedule ${res.statusCode} ${res.body}');
      return null;
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final raw  = json['schedule'] as Map<String, dynamic>?;
    return raw == null ? null : DeviceSchedule.fromJson(raw);
  }

  Future<bool> clearDeviceSchedule(String deviceId) async {
    final res = await http.post(
      _uri('/commands/schedule/clear'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'device_id': deviceId}),
    );
    if (res.statusCode != 200) {
      debugPrint('MonitoringService.clearDeviceSchedule ${res.statusCode} ${res.body}');
      return false;
    }
    return true;
  }
}

// ── Routine model ─────────────────────────────────────────────────────────

class Routine {
  final String id;
  final String name;
  // Raw rule dicts; handled opaquely on the client — the server is the only
  // place that interprets them. Kept in the model only so the "save current
  // state as routine" flow can round-trip them.
  final List<Map<String, dynamic>> rules;

  Routine({required this.id, required this.name, required this.rules});

  factory Routine.fromJson(Map<String, dynamic> json) {
    final raw = json['rules'] as List<dynamic>? ?? const [];
    return Routine(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      rules: raw
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

// ── DeviceSchedule model ──────────────────────────────────────────────────────

class DeviceSchedule {
  final String id;
  final int?    dailyMinutes;
  final int?    allowedStartHour;
  final int?    allowedEndHour;
  final String  appliesTo;   // 'all' | 'weekdays' | 'weekends'
  final bool    active;

  const DeviceSchedule({
    required this.id,
    this.dailyMinutes,
    this.allowedStartHour,
    this.allowedEndHour,
    required this.appliesTo,
    required this.active,
  });

  factory DeviceSchedule.fromJson(Map<String, dynamic> json) => DeviceSchedule(
        id:               json['id']                as String,
        dailyMinutes:     json['daily_minutes']     as int?,
        allowedStartHour: json['allowed_start_hour'] as int?,
        allowedEndHour:   json['allowed_end_hour']  as int?,
        appliesTo:        json['applies_to']        as String? ?? 'all',
        active:           json['active']            as bool?   ?? true,
      );

  bool get hasDailyLimit => dailyMinutes != null;
  bool get hasActiveHours =>
      allowedStartHour != null && allowedEndHour != null;
}

// ── TodaySummary models ───────────────────────────────────────────────────────

class TodaySummaryPayload {
  final int todayScreenTime;
  final int yesterdayScreenTime;
  final int weeklyAverage;
  final String usageLabel;
  final String usageMessage;
  final List<WeeklyDay> weeklyData;
  final List<HourlyBucket> hourlyData;
  final int? peakHour;
  final String peakHourLabel;
  final List<AppStat> topApps;
  final List<CategoryBreakdown> categoryBreakdown;
  final List<RecentAttempt> recentBlockedAttempts;
  final int totalBlockedToday;
  final int totalBlockedAll;
  final List<InsightItem> insights;
  final int? lastUploadAt;   // epoch ms of most recent device ingest for today
  final int? firstUseTs;     // epoch ms of today's first foreground start
  final int? lastUseTs;      // epoch ms of today's last foreground end

  TodaySummaryPayload({
    required this.todayScreenTime,
    required this.yesterdayScreenTime,
    required this.weeklyAverage,
    required this.usageLabel,
    required this.usageMessage,
    required this.weeklyData,
    required this.hourlyData,
    required this.peakHour,
    required this.peakHourLabel,
    required this.topApps,
    required this.categoryBreakdown,
    required this.recentBlockedAttempts,
    required this.totalBlockedToday,
    required this.totalBlockedAll,
    required this.insights,
    required this.lastUploadAt,
    required this.firstUseTs,
    required this.lastUseTs,
  });

  factory TodaySummaryPayload.fromJson(Map<String, dynamic> json) {
    return TodaySummaryPayload(
      todayScreenTime: (json['today_screen_time'] as num?)?.toInt() ?? 0,
      yesterdayScreenTime: (json['yesterday_screen_time'] as num?)?.toInt() ?? 0,
      weeklyAverage: (json['weekly_average'] as num?)?.toInt() ?? 0,
      usageLabel: json['usage_label'] as String? ?? 'None',
      usageMessage: json['usage_message'] as String? ?? '',
      weeklyData: (json['weekly_data'] as List<dynamic>? ?? [])
          .map((e) => WeeklyDay.fromJson(e as Map<String, dynamic>))
          .toList(),
      hourlyData: (json['hourly_data'] as List<dynamic>? ?? [])
          .map((e) => HourlyBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
      peakHour: (json['peak_hour'] as num?)?.toInt(),
      peakHourLabel: json['peak_hour_label'] as String? ?? '',
      topApps: (json['top_apps'] as List<dynamic>? ?? [])
          .map((e) => AppStat.fromJson(e as Map<String, dynamic>))
          .toList(),
      categoryBreakdown: (json['category_breakdown'] as List<dynamic>? ?? [])
          .map((e) => CategoryBreakdown.fromJson(e as Map<String, dynamic>))
          .toList(),
      recentBlockedAttempts: (json['recent_blocked_attempts'] as List<dynamic>? ?? [])
          .map((e) => RecentAttempt.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalBlockedToday: (json['total_blocked_today'] as num?)?.toInt() ?? 0,
      totalBlockedAll: (json['total_blocked_all'] as num?)?.toInt() ?? 0,
      insights: (json['insights'] as List<dynamic>? ?? [])
          .map((e) => InsightItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastUploadAt: (json['last_upload_at'] as num?)?.toInt(),
      firstUseTs: (json['first_use_ts'] as num?)?.toInt(),
      lastUseTs: (json['last_use_ts'] as num?)?.toInt(),
    );
  }
}

class CategoryBreakdown {
  final String category;
  final int timeMs;
  final double percent;

  CategoryBreakdown({
    required this.category,
    required this.timeMs,
    required this.percent,
  });

  factory CategoryBreakdown.fromJson(Map<String, dynamic> json) {
    return CategoryBreakdown(
      category: json['category'] as String? ?? 'Other',
      timeMs: (json['time_ms'] as num?)?.toInt() ?? 0,
      percent: (json['percent'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class HourlyBucket {
  final int hour;
  final int timeMs;
  final String? topCategory;   // semantic category of the hour's top package
  final String? topPkg;        // package name of the top package (for drill-in)

  HourlyBucket({
    required this.hour,
    required this.timeMs,
    this.topCategory,
    this.topPkg,
  });

  factory HourlyBucket.fromJson(Map<String, dynamic> json) {
    return HourlyBucket(
      hour: (json['hour'] as num?)?.toInt() ?? 0,
      timeMs: (json['time_ms'] as num?)?.toInt() ?? 0,
      topCategory: json['top_category'] as String?,
      topPkg: json['top_pkg'] as String?,
    );
  }
}

class WeeklyDay {
  final String date;
  final String dayLabel;
  final int screenTime;
  final bool isToday;

  WeeklyDay({
    required this.date,
    required this.dayLabel,
    required this.screenTime,
    required this.isToday,
  });

  factory WeeklyDay.fromJson(Map<String, dynamic> json) {
    return WeeklyDay(
      date: json['date'] as String,
      dayLabel: json['day_label'] as String,
      screenTime: (json['screen_time'] as num?)?.toInt() ?? 0,
      isToday: json['is_today'] as bool? ?? false,
    );
  }
}

class AppStat {
  final String name;
  final String packageName;
  final int time;
  final int sessionCount;
  final int longestSessionMs;
  final String? icon;

  AppStat({
    required this.name,
    required this.packageName,
    required this.time,
    required this.sessionCount,
    required this.longestSessionMs,
    this.icon,
  });

  factory AppStat.fromJson(Map<String, dynamic> json) {
    return AppStat(
      name: json['name'] as String? ?? json['package_name'] as String? ?? '?',
      packageName: json['package_name'] as String? ?? '',
      time: (json['time'] as num?)?.toInt() ?? 0,
      sessionCount: (json['session_count'] as num?)?.toInt() ?? 0,
      longestSessionMs: (json['longest_session_ms'] as num?)?.toInt() ?? 0,
      icon: json['icon'] as String?,
    );
  }
}

class RecentAttempt {
  final String appName;
  final String packageName;
  final String timeLabel;
  final String timeHm;          // "HH:MM" in device-local time, always present
  final String attemptDate;     // ISO yyyy-MM-dd in device-local time
  final String dayHeader;       // "Today" / "Yesterday" / "Mon 21 Apr"
  final int attemptTs;          // epoch ms
  final String? icon;
  // Backend reason code: PARENT_BLOCKED | DAILY_BUDGET_REACHED |
  // OUTSIDE_ALLOWED_HOURS. Empty on older payloads pre-Layer-3.
  final String reason;

  RecentAttempt({
    required this.appName,
    required this.packageName,
    required this.timeLabel,
    required this.timeHm,
    required this.attemptDate,
    required this.dayHeader,
    required this.attemptTs,
    this.icon,
    this.reason = '',
  });

  factory RecentAttempt.fromJson(Map<String, dynamic> json) {
    final label = json['time_label'] as String? ?? '';
    // Back-compat fallbacks for older payloads that only ship time_label.
    final hm = (json['time_hm'] as String?) ??
        (label.contains(' ') ? label.split(' ').last : label);
    final header = (json['day_header'] as String?) ??
        (label.startsWith('Today')
            ? 'Today'
            : label.startsWith('Yesterday')
                ? 'Yesterday'
                : 'Earlier');
    return RecentAttempt(
      appName: json['app_name'] as String? ?? json['package_name'] as String? ?? '?',
      packageName: json['package_name'] as String? ?? '',
      timeLabel: label,
      timeHm: hm,
      attemptDate: json['attempt_date'] as String? ?? '',
      dayHeader: header,
      attemptTs: (json['attempt_ts'] as num?)?.toInt() ?? 0,
      icon: json['icon'] as String?,
      reason: json['reason'] as String? ?? '',
    );
  }
}

class InsightItem {
  final String icon;
  final String text;
  final String severity;   // 'high' | 'medium' | 'low' — defaults to 'low'

  InsightItem({
    required this.icon,
    required this.text,
    this.severity = 'low',
  });

  factory InsightItem.fromJson(Map<String, dynamic> json) {
    return InsightItem(
      icon: json['icon'] as String? ?? 'info',
      text: json['text'] as String? ?? '',
      severity: (json['severity'] as String? ?? 'low'),
    );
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
  // Enforcement-capability flags. null = unknown / not yet reported (older
  // device build). Parent UI shows a warning banner when any is explicitly
  // false.
  final bool? usageAccessGranted;
  final bool? accessibilityEnabled;
  final bool? batteryIgnored;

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
    this.usageAccessGranted,
    this.accessibilityEnabled,
    this.batteryIgnored,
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
      usageAccessGranted: json['usage_access_granted'] as bool?,
      accessibilityEnabled: json['accessibility_enabled'] as bool?,
      batteryIgnored: json['battery_ignored'] as bool?,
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
  final String  packageName;
  final String  appName;
  final int     timestamp;
  final String  reason;
  final String? icon;

  BlockedAttemptRow({
    required this.packageName,
    required this.appName,
    required this.timestamp,
    required this.reason,
    this.icon,
  });

  factory BlockedAttemptRow.fromJson(Map<String, dynamic> json) {
    return BlockedAttemptRow(
      packageName: json['package_name'] as String,
      appName:     json['app_name']     as String? ?? json['package_name'] as String,
      timestamp:   (json['timestamp']   as num).toInt(),
      reason:      json['reason']       as String? ?? '',
      icon:        json['icon']         as String?,
    );
  }
}

class InstalledApp {
  final String packageName;
  final String appName;
  final String? iconBase64;

  InstalledApp({required this.packageName, required this.appName, this.iconBase64});

  factory InstalledApp.fromJson(Map<String, dynamic> json) {
    return InstalledApp(
      packageName: json['package_name'] as String,
      appName: json['app_name'] as String? ?? json['package_name'] as String,
      iconBase64: json['icon'] as String?,
    );
  }
}

// ── AppUsageDetail models ─────────────────────────────────────────────────────

class AppUsageDetailPayload {
  final List<AppUsageEntry> apps;

  AppUsageDetailPayload({required this.apps});

  factory AppUsageDetailPayload.fromJson(Map<String, dynamic> json) {
    return AppUsageDetailPayload(
      apps: (json['apps'] as List<dynamic>? ?? [])
          .map((e) => AppUsageEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AppUsageEntry {
  final String packageName;
  final String appName;
  final String? icon;
  final int timeMs;
  final bool isBlocked;
  final String category;
  final String state; // ALLOWED | BLOCKED | LIMITED
  // Reason the parent gave when the most recent BLOCK was issued.
  // Empty when ALLOWED or when the parent skipped the reason picker.
  final String blockReason;
  // Limit fields — populated only when state == LIMITED. All three may be
  // independently null (e.g. an hours-only limit has no daily_minutes).
  final int? limitMinutes;
  final int? allowedStartHour;
  final int? allowedEndHour;

  AppUsageEntry({
    required this.packageName,
    required this.appName,
    this.icon,
    required this.timeMs,
    required this.isBlocked,
    required this.category,
    required this.state,
    this.blockReason = '',
    this.limitMinutes,
    this.allowedStartHour,
    this.allowedEndHour,
  });

  AppUsageEntry copyWith({
    bool? isBlocked,
    String? state,
    String? blockReason,
    int? limitMinutes,
    int? allowedStartHour,
    int? allowedEndHour,
    bool clearLimit = false,
  }) {
    return AppUsageEntry(
      packageName: packageName,
      appName: appName,
      icon: icon,
      timeMs: timeMs,
      isBlocked: isBlocked ?? this.isBlocked,
      category: category,
      state: state ?? this.state,
      blockReason: blockReason ?? this.blockReason,
      // `clearLimit` is the explicit way to drop limit fields back to null
      // when the parent moves an app from LIMITED to another state — copyWith
      // can't otherwise distinguish "not provided" from "set to null".
      limitMinutes: clearLimit ? null : (limitMinutes ?? this.limitMinutes),
      allowedStartHour:
          clearLimit ? null : (allowedStartHour ?? this.allowedStartHour),
      allowedEndHour:
          clearLimit ? null : (allowedEndHour ?? this.allowedEndHour),
    );
  }

  factory AppUsageEntry.fromJson(Map<String, dynamic> json) {
    final blocked = json['is_blocked'] as bool? ?? false;
    return AppUsageEntry(
      packageName: json['package_name'] as String? ?? '',
      appName: json['app_name'] as String? ?? json['package_name'] as String? ?? '?',
      icon: json['icon'] as String?,
      timeMs: (json['time_ms'] as num?)?.toInt() ?? 0,
      isBlocked: blocked,
      category: json['category'] as String? ?? 'Other',
      state: json['state'] as String? ?? (blocked ? 'BLOCKED' : 'ALLOWED'),
      blockReason: json['block_reason'] as String? ?? '',
      limitMinutes: (json['limit_minutes'] as num?)?.toInt(),
      allowedStartHour: (json['allowed_start_hour'] as num?)?.toInt(),
      allowedEndHour: (json['allowed_end_hour'] as num?)?.toInt(),
    );
  }
}
