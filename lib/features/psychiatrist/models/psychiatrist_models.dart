// Models for the AI psychiatrist report viewer + warnings inbox.

class PsychiatristReport {
  final String id;
  final String childId;
  final DateTime weekStart;
  final DateTime weekEnd;
  final String status;
  final String summary;
  final Map<String, dynamic> diagnosis;
  final Map<String, dynamic> rawMetrics;
  final bool seenByParent;

  PsychiatristReport({
    required this.id,
    required this.childId,
    required this.weekStart,
    required this.weekEnd,
    required this.status,
    required this.summary,
    required this.diagnosis,
    required this.rawMetrics,
    required this.seenByParent,
  });

  factory PsychiatristReport.fromJson(Map<String, dynamic> j) => PsychiatristReport(
        id: j['id'] as String,
        childId: (j['child_id'] ?? '') as String,
        weekStart: DateTime.tryParse(j['week_start'] as String? ?? '') ?? DateTime.now(),
        weekEnd: DateTime.tryParse(j['week_end'] as String? ?? '') ?? DateTime.now(),
        status: (j['status'] ?? 'PENDING') as String,
        summary: (j['summary'] ?? '') as String,
        diagnosis: Map<String, dynamic>.from((j['diagnosis'] as Map?) ?? const {}),
        rawMetrics: Map<String, dynamic>.from((j['raw_metrics'] as Map?) ?? const {}),
        seenByParent: j['seen_by_parent'] == true,
      );

  int? get wellbeingScore => (diagnosis['wellbeing_score'] as num?)?.toInt();
  String get headline => diagnosis['headline'] as String? ?? 'Weekly report';
  List<dynamic> get themes => (diagnosis['themes'] as List?) ?? const [];
  List<dynamic> get actions => (diagnosis['actions'] as List?) ?? const [];
}

class PsychiatristWarning {
  final String id;
  final String childId;
  final String severity;
  final String patternKey;
  final String title;
  final String message;
  final String suggestedAction;
  final Map<String, dynamic> evidence;
  final bool acknowledged;
  final DateTime createdAt;

  PsychiatristWarning({
    required this.id,
    required this.childId,
    required this.severity,
    required this.patternKey,
    required this.title,
    required this.message,
    required this.suggestedAction,
    required this.evidence,
    required this.acknowledged,
    required this.createdAt,
  });

  factory PsychiatristWarning.fromJson(Map<String, dynamic> j) => PsychiatristWarning(
        id: j['id'] as String,
        childId: (j['child_id'] ?? '') as String,
        severity: (j['severity'] ?? 'INFO') as String,
        patternKey: (j['pattern_key'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        message: (j['message'] ?? '') as String,
        suggestedAction: (j['suggested_action'] ?? '') as String,
        evidence: Map<String, dynamic>.from((j['evidence'] as Map?) ?? const {}),
        acknowledged: j['acknowledged'] == true,
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
