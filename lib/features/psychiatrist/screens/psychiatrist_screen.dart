// Parent-facing Family Wellbeing screen.
//
//  "Now" tab     — traffic-light status, domain factors, mood timeline,
//                  gentle nudges (with conversation starters + safety tier),
//                  and a grounded "Ask" box.
//  "Reports" tab — weekly digests (strengths-first).
//
// This is a supportive companion, not a clinical tool. No diagnoses anywhere.

import 'package:flutter/material.dart';

import '../data/psychiatrist_api.dart';
import '../models/psychiatrist_models.dart';

class PsychiatristScreen extends StatefulWidget {
  const PsychiatristScreen({super.key, required this.parentId, required this.childId});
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
  String? _flash;

  WellbeingStatus _status = WellbeingStatus.empty;
  List<MoodPoint> _moods = const [];
  List<PsychiatristReport> _reports = const [];
  List<PsychiatristWarning> _warnings = const [];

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
      _api.statusForChild(widget.childId),
      _api.moodHistory(widget.childId, days: 21),
      _api.reportsForParent(widget.parentId),
      _api.warningsForParent(widget.parentId),
    ]);
    if (!mounted) return;
    setState(() {
      _status = r[0] as WellbeingStatus;
      _moods = r[1] as List<MoodPoint>;
      _reports = r[2] as List<PsychiatristReport>;
      _warnings = r[3] as List<PsychiatristWarning>;
      _loading = false;
    });
  }

  Future<void> _refreshAll() async {
    setState(() => _flash = 'Refreshing…');
    await _api.generateNow(childId: widget.childId);
    await _api.scanNow(widget.childId);
    if (!mounted) return;
    setState(() => _flash = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Wellbeing'),
        bottom: TabBar(controller: _tab, tabs: const [
          Tab(text: 'Now'),
          Tab(text: 'Reports'),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loading ? null : _refreshAll,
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
                child: TabBarView(controller: _tab, children: [
                  _NowTab(
                    status: _status, moods: _moods, warnings: _warnings,
                    api: _api, childId: widget.childId, onChanged: _load,
                  ),
                  _ReportsTab(reports: _reports, api: _api, onSeen: _load),
                ]),
              ),
            ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// NOW TAB
// ─────────────────────────────────────────────────────────────────────────

class _NowTab extends StatelessWidget {
  const _NowTab({
    required this.status,
    required this.moods,
    required this.warnings,
    required this.api,
    required this.childId,
    required this.onChanged,
  });
  final WellbeingStatus status;
  final List<MoodPoint> moods;
  final List<PsychiatristWarning> warnings;
  final PsychiatristApi api;
  final String childId;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final safety = warnings.where((w) => w.isSafety).toList();
    final normal = warnings.where((w) => !w.isSafety).toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _statusCard(),
        const SizedBox(height: 12),
        if (moods.isNotEmpty) _moodTimeline(),
        if (moods.isNotEmpty) const SizedBox(height: 12),
        if (safety.isNotEmpty) ...[
          for (final w in safety) _SafetyCard(w: w, api: api, onAck: onChanged),
          const SizedBox(height: 8),
        ],
        const Text('Gentle observations',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 6),
        if (normal.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('All steady — nothing needs your attention right now. 💜'),
          )
        else
          for (final w in normal) _NudgeCard(w: w, api: api, onAck: onChanged),
        const SizedBox(height: 12),
        _AskBox(api: api, childId: childId),
      ],
    );
  }

  Widget _statusCard() {
    final c = _tierColor(status.tier);
    final factors = status.topFactors;
    return Card(
      color: c.withOpacity(0.10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: c,
              child: Text('${status.score}',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_tierLabel(status.tier),
                    style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(height: 2),
                Text(status.headline, style: const TextStyle(color: Colors.black87)),
              ]),
            ),
          ]),
          if (factors.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: factors.take(6).map((f) {
                final m = f as Map;
                final score = (m['score'] as num?)?.toInt();
                final trend = m['trend'] as String?;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.black12),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${m['label']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    Text(score == null ? '—' : '$score',
                        style: TextStyle(fontSize: 12, color: _scoreColor(score))),
                    const SizedBox(width: 2),
                    Icon(_trendIcon(trend), size: 14, color: _trendColor(trend)),
                  ]),
                );
              }).toList(),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _moodTimeline() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: const [
            Icon(Icons.favorite, size: 18, color: Colors.deepPurple),
            SizedBox(width: 6),
            Text('Mood check-ins', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            height: 60,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: moods.map((p) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Container(
                      height: 12.0 + p.mood * 9.0,
                      decoration: BoxDecoration(
                        color: _moodColor(p.mood),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 4),
          const Text('Last few weeks · taller & greener = happier',
              style: TextStyle(fontSize: 11, color: Colors.black45)),
        ]),
      ),
    );
  }
}

class _NudgeCard extends StatelessWidget {
  const _NudgeCard({required this.w, required this.api, required this.onAck});
  final PsychiatristWarning w;
  final PsychiatristApi api;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 14, backgroundColor: _sevColor(w.severity),
                child: Icon(_icon(w.patternKey), color: Colors.white, size: 16)),
            const SizedBox(width: 8),
            Expanded(child: Text(w.title, style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 8),
          Text(w.message),
          if (w.conversationStarter.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EEFF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.chat_bubble_outline, size: 16, color: Colors.deepPurple),
                const SizedBox(width: 6),
                Expanded(child: Text(w.conversationStarter,
                    style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.deepPurple))),
              ]),
            ),
          ],
          if (w.suggestedAction.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lightbulb_outline, size: 16, color: Colors.teal),
              const SizedBox(width: 6),
              Expanded(child: Text(w.suggestedAction, style: const TextStyle(color: Colors.teal))),
            ]),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async { await api.acknowledge(w.id); onAck(); },
              child: const Text('Got it'),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard({required this.w, required this.api, required this.onAck});
  final PsychiatristWarning w;
  final PsychiatristApi api;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.red, width: 1.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.favorite, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text(w.title,
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))),
          ]),
          const SizedBox(height: 8),
          Text(w.message),
          if (w.conversationStarter.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(w.conversationStarter,
                style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.black87)),
          ],
          if (w.suggestedAction.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(w.suggestedAction, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 6),
          const Text(
            'This is not a diagnosis. If you are ever worried about your child\'s '
            'safety, contact your pediatrician or local emergency / crisis line.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async { await api.acknowledge(w.id); onAck(); },
              child: const Text('Understood'),
            ),
          ),
        ]),
      ),
    );
  }
}

class _AskBox extends StatefulWidget {
  const _AskBox({required this.api, required this.childId});
  final PsychiatristApi api;
  final String childId;
  @override
  State<_AskBox> createState() => _AskBoxState();
}

class _AskBoxState extends State<_AskBox> {
  final _ctrl = TextEditingController();
  String? _answer;
  bool _busy = false;

  Future<void> _ask() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) return;
    setState(() { _busy = true; _answer = null; });
    final a = await widget.api.ask(widget.childId, q);
    if (!mounted) return;
    setState(() { _busy = false; _answer = a; });
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFF6F4FF),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: const [
            Icon(Icons.support_agent, color: Colors.deepPurple),
            SizedBox(width: 8),
            Text('Ask about your child', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            decoration: const InputDecoration(
              hintText: 'e.g. How can I help with bedtime this week?',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            minLines: 1, maxLines: 3,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _busy ? null : _ask,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send, size: 16),
              label: const Text('Ask'),
            ),
          ),
          if (_answer != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
              child: Text(_answer!),
            ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// REPORTS TAB
// ─────────────────────────────────────────────────────────────────────────

class _ReportsTab extends StatelessWidget {
  const _ReportsTab({required this.reports, required this.api, required this.onSeen});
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
            child: Text(r.wellbeingScore?.toString() ?? '?', style: const TextStyle(color: Colors.white)),
          ),
          title: Text(r.headline),
          subtitle: Text('${_d(r.weekStart)} – ${_d(r.weekEnd)}'),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (r.strengths.isNotEmpty) ...[
                  const Text('What\'s going well', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final s in r.strengths)
                    Padding(padding: const EdgeInsets.only(top: 4, bottom: 2),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('💚 '), Expanded(child: Text(s.toString())),
                        ])),
                  const SizedBox(height: 10),
                ],
                if (r.themes.isNotEmpty) ...[
                  const Text('Gentle observations', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final t in r.themes)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(margin: const EdgeInsets.only(top: 6, right: 8), width: 8, height: 8,
                            decoration: BoxDecoration(color: _sevColor((t as Map)['severity'] as String?), shape: BoxShape.circle)),
                        Expanded(child: RichText(text: TextSpan(
                          style: DefaultTextStyle.of(context).style,
                          children: [
                            TextSpan(text: '${t['theme']}: ', style: const TextStyle(fontWeight: FontWeight.bold)),
                            TextSpan(text: t['detail'] as String? ?? ''),
                          ]))),
                      ]),
                    ),
                  const SizedBox(height: 10),
                ],
                if (r.conversationStarters.isNotEmpty) ...[
                  const Text('Ways to bring it up', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final c in r.conversationStarters)
                    Padding(padding: const EdgeInsets.only(top: 4),
                        child: Text(c.toString(), style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.deepPurple))),
                  const SizedBox(height: 10),
                ],
                if (r.actions.isNotEmpty) ...[
                  const Text('Small steps to try', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final a in r.actions)
                    ListTile(dense: true, contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.check_box_outline_blank), title: Text(a.toString())),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: r.seenByParent ? null : () async { await api.markReportSeen(r.id); onSeen(); },
                    child: Text(r.seenByParent ? 'Seen' : 'Mark as read'),
                  ),
                ),
              ]),
            ),
          ],
        ),
      )).toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────

String _d(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

Color _tierColor(String tier) {
  switch (tier) {
    case 'THRIVING': return Colors.green;
    case 'STEADY': return Colors.teal;
    case 'WATCH': return Colors.amber.shade800;
    case 'REACH_OUT': return Colors.redAccent;
    default: return Colors.blueGrey;
  }
}

String _tierLabel(String tier) {
  switch (tier) {
    case 'THRIVING': return 'Thriving';
    case 'STEADY': return 'Steady';
    case 'WATCH': return 'Worth a look';
    case 'REACH_OUT': return 'Time to check in';
    default: return tier;
  }
}

Color _scoreColor(int? s) {
  if (s == null) return Colors.grey;
  if (s >= 75) return Colors.green;
  if (s >= 55) return Colors.amber.shade800;
  return Colors.redAccent;
}

Color _moodColor(int m) {
  switch (m) {
    case 5: return Colors.green;
    case 4: return Colors.lightGreen;
    case 3: return Colors.amber;
    case 2: return Colors.orange;
    default: return Colors.redAccent;
  }
}

IconData _trendIcon(String? t) {
  switch (t) {
    case 'up': return Icons.arrow_upward;
    case 'down': return Icons.arrow_downward;
    default: return Icons.remove;
  }
}

Color _trendColor(String? t) {
  switch (t) {
    case 'up': return Colors.green;
    case 'down': return Colors.redAccent;
    default: return Colors.black38;
  }
}

Color _sevColor(String? sev) {
  switch (sev) {
    case 'HIGH':
    case 'CRITICAL': return Colors.red;
    case 'MEDIUM': return Colors.orange;
    case 'LOW': return Colors.amber;
    default: return Colors.blue;
  }
}

IconData _icon(String pk) {
  switch (pk) {
    case 'SLEEP_DISRUPTION': return Icons.bedtime;
    case 'GAMING_DOMINANCE': return Icons.sports_esports;
    case 'WITHDRAWAL': return Icons.trending_down;
    case 'CONNECTION_DROP': return Icons.favorite_border;
    case 'MOOD_DECLINE': return Icons.sentiment_dissatisfied;
    case 'FRUSTRATION_RISE': return Icons.lock;
    default: return Icons.info_outline;
  }
}
