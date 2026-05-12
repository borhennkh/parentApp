// Parent-facing AI psychiatrist UI:
//   - Weekly report viewer (markdown summary + structured findings)
//   - Warnings inbox (severity-coded, ack flow)
//
// Both pull from /api/v2/psychiatrist/*. A "Generate now" button forces
// a fresh weekly report (calls Mistral if MISTRAL_API_KEY is set on the
// server, otherwise the deterministic heuristic).

import 'package:flutter/material.dart';

import '../data/psychiatrist_api.dart';
import '../models/psychiatrist_models.dart';

class PsychiatristScreen extends StatefulWidget {
  const PsychiatristScreen({
    super.key,
    required this.parentId,
    required this.childId,
  });
  final String parentId;
  final String childId;

  @override
  State<PsychiatristScreen> createState() => _PsychiatristScreenState();
}

class _PsychiatristScreenState extends State<PsychiatristScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _api = PsychiatristApi();
  bool _loading = true;
  List<PsychiatristReport> _reports = const [];
  List<PsychiatristWarning> _warnings = const [];
  String? _flash;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await Future.wait<dynamic>([
      _api.reportsForParent(widget.parentId),
      _api.warningsForParent(widget.parentId),
    ]);
    if (!mounted) return;
    setState(() {
      _reports = r[0] as List<PsychiatristReport>;
      _warnings = r[1] as List<PsychiatristWarning>;
      _loading = false;
    });
  }

  Future<void> _generate() async {
    setState(() => _flash = 'Generating report…');
    final report = await _api.generateNow(childId: widget.childId);
    final created = await _api.scanNow(widget.childId);
    if (!mounted) return;
    setState(() => _flash = report != null
        ? 'Report ready. $created new warning(s).'
        : 'Could not generate.');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Wellbeing'),
        bottom: TabBar(controller: _tab, tabs: [
          Tab(text: 'Reports (${_reports.length})'),
          Tab(text: 'Warnings (${_warnings.length})'),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _generate,
            tooltip: 'Generate now',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              if (_flash != null)
                Container(
                  width: double.infinity,
                  color: Colors.amber.shade50,
                  padding: const EdgeInsets.all(8),
                  child: Text(_flash!, textAlign: TextAlign.center),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tab,
                  children: [
                    _ReportsList(reports: _reports, api: _api, onSeen: _load),
                    _WarningsList(warnings: _warnings, api: _api, onAck: _load),
                  ],
                ),
              ),
            ]),
    );
  }
}

class _ReportsList extends StatelessWidget {
  const _ReportsList({required this.reports, required this.api, required this.onSeen});
  final List<PsychiatristReport> reports;
  final PsychiatristApi api;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return const Center(child: Text('No reports yet — tap refresh to generate one.'));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: reports.map((r) => Card(
        child: ExpansionTile(
          initiallyExpanded: !r.seenByParent && r == reports.first,
          leading: CircleAvatar(
            backgroundColor: _scoreColor(r.wellbeingScore),
            child: Text(r.wellbeingScore?.toString() ?? '?',
                style: const TextStyle(color: Colors.white)),
          ),
          title: Text(r.headline),
          subtitle: Text('${_d(r.weekStart)} – ${_d(r.weekEnd)}'),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final t in r.themes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          margin: const EdgeInsets.only(top: 6, right: 8),
                          width: 8, height: 8,
                          decoration: BoxDecoration(
                            color: _severityColor((t as Map)['severity'] as String?),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: DefaultTextStyle.of(context).style,
                              children: [
                                TextSpan(text: '${t['theme']}: ', style: const TextStyle(fontWeight: FontWeight.bold)),
                                TextSpan(text: t['detail'] as String? ?? ''),
                              ],
                            ),
                          ),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  const Text('Small steps to try', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final a in r.actions) ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_box_outline_blank),
                    title: Text(a.toString()),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: r.seenByParent
                          ? null
                          : () async {
                              await api.markReportSeen(r.id);
                              onSeen();
                            },
                      child: Text(r.seenByParent ? 'Seen' : 'Mark as read'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      )).toList(),
    );
  }

  String _d(DateTime t) => '${t.year}-${t.month.toString().padLeft(2,'0')}-${t.day.toString().padLeft(2,'0')}';

  Color _scoreColor(int? s) {
    if (s == null) return Colors.grey;
    if (s >= 75) return Colors.green;
    if (s >= 50) return Colors.amber.shade700;
    return Colors.redAccent;
  }

  Color _severityColor(String? sev) {
    switch (sev) {
      case 'HIGH':
      case 'CRITICAL':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      case 'LOW':
        return Colors.amber;
      default:
        return Colors.blue;
    }
  }
}

class _WarningsList extends StatelessWidget {
  const _WarningsList({required this.warnings, required this.api, required this.onAck});
  final List<PsychiatristWarning> warnings;
  final PsychiatristApi api;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    if (warnings.isEmpty) {
      return const Center(child: Text('All clear — no open warnings.'));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: warnings.map((w) => Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: _color(w.severity),
            child: Icon(_icon(w.patternKey), color: Colors.white, size: 18),
          ),
          title: Text(w.title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(w.message),
              if (w.suggestedAction.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.lightbulb_outline, size: 16, color: Colors.deepPurple),
                  const SizedBox(width: 4),
                  Expanded(child: Text(w.suggestedAction, style: const TextStyle(color: Colors.deepPurple))),
                ]),
              ],
            ],
          ),
          trailing: TextButton(
            onPressed: () async {
              await api.acknowledge(w.id);
              onAck();
            },
            child: const Text('Got it'),
          ),
        ),
      )).toList(),
    );
  }

  IconData _icon(String pk) {
    switch (pk) {
      case 'SLEEP_DISRUPTION': return Icons.bedtime;
      case 'GAMING_SPIKE': return Icons.sports_esports;
      case 'EDU_ABANDONMENT': return Icons.school;
      case 'LOW_ENGAGEMENT': return Icons.trending_down;
      case 'BLOCKED_PERSISTENCE': return Icons.lock;
      default: return Icons.warning;
    }
  }

  Color _color(String sev) {
    switch (sev) {
      case 'HIGH':
      case 'CRITICAL': return Colors.red;
      case 'MEDIUM': return Colors.orange;
      case 'LOW': return Colors.amber;
      default: return Colors.blue;
    }
  }
}
