// Parent-facing Family Wellbeing screen.
//
// Modern hero-based redesign matching BondDashboard aesthetic:
//   • Hero gradient whose colour reflects the traffic-light wellbeing tier
//   • Floating "score + headline + factor chips" card overlapping the hero
//   • Tabbed content — "Now" (status + moods + nudges + Ask) and "Reports"
//
// This is a supportive companion, not a clinical tool. No diagnoses anywhere.

import 'package:flutter/material.dart';

import '../../bonding/widgets/bond_design.dart';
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
    final tierColor = _tierColor(_status.tier);
    final heroGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [tierColor, _darken(tierColor)],
    );

    return Scaffold(
      backgroundColor: BondPal.bg,
      body: RefreshIndicator(
        color: BondPal.teal,
        onRefresh: () async => _loading ? null : await _refreshAll(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: BondHero(
                gradient: heroGradient,
                title: 'Family Wellbeing',
                subtitle: _loading
                    ? 'Loading…'
                    : _tierLabel(_status.tier),
                emoji: '🌱',
                trailing: Material(
                  color: Colors.white.withOpacity(0.22),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _loading ? null : _refreshAll,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.refresh_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ),
                height: 200,
              ),
            ),
            // Floating status card overlapping the hero
            if (!_loading)
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _statusCard(tierColor),
                  ),
                ),
              ),
            if (_flash != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: BondPal.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BondPal.amber.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 14, height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: BondPal.amber),
                        ),
                        const SizedBox(width: 10),
                        Text(_flash!,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: BondPal.dark)),
                      ],
                    ),
                  ),
                ),
              ),
            // Tab bar (styled)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, _loading ? 16 : 0, 16, 8),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: BondPal.purpleFaint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TabBar(
                    controller: _tab,
                    indicator: BoxDecoration(
                      color: BondPal.purple,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: BondPal.purple.withOpacity(0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: BondPal.muted,
                    labelStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                    unselectedLabelStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    tabs: const [
                      Tab(text: 'Now'),
                      Tab(text: 'Reports'),
                    ],
                  ),
                ),
              ),
            ),
            SliverFillRemaining(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: BondPal.purple),
                    )
                  : TabBarView(controller: _tab, children: [
                      _NowTab(
                        moods: _moods,
                        warnings: _warnings,
                        api: _api,
                        childId: widget.childId,
                        onChanged: _load,
                      ),
                      _ReportsTab(
                          reports: _reports, api: _api, onSeen: _load),
                    ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusCard(Color tierColor) {
    final factors = _status.topFactors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: tierColor.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [tierColor, _darken(tierColor)],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tierColor.withOpacity(0.40),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                '${_status.score}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_tierLabel(_status.tier),
                      style: TextStyle(
                          color: tierColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 17)),
                  const SizedBox(height: 4),
                  Text(_status.headline,
                      style: const TextStyle(
                          fontSize: 13,
                          color: BondPal.dark,
                          height: 1.3)),
                ],
              ),
            ),
          ]),
          if (factors.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(color: BondPal.border, height: 1),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: factors.take(6).map((f) {
                final m = f as Map;
                final score = (m['score'] as num?)?.toInt();
                final trend = m['trend'] as String?;
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: BondPal.bg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: BondPal.border),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${m['label']}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: BondPal.dark)),
                    const SizedBox(width: 6),
                    Text(score == null ? '—' : '$score',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _scoreColor(score))),
                    const SizedBox(width: 4),
                    Icon(_trendIcon(trend),
                        size: 13, color: _trendColor(trend)),
                  ]),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// NOW TAB
// ─────────────────────────────────────────────────────────────────────────

class _NowTab extends StatelessWidget {
  const _NowTab({
    required this.moods,
    required this.warnings,
    required this.api,
    required this.childId,
    required this.onChanged,
  });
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (moods.isNotEmpty) ...[
          _moodTimeline(),
          const SizedBox(height: 14),
        ],
        if (safety.isNotEmpty) ...[
          ...safety.map((w) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SafetyCard(w: w, api: api, onAck: onChanged),
              )),
          const SizedBox(height: 8),
        ],
        const BondSectionTitle('GENTLE OBSERVATIONS'),
        if (normal.isEmpty)
          BondCard(
            child: Row(children: [
              Container(
                width: 36, height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BondPal.success.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline_rounded,
                    color: BondPal.success, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'All steady — nothing needs your attention right now. 💜',
                  style: TextStyle(
                      fontSize: 13,
                      color: BondPal.dark,
                      height: 1.4),
                ),
              ),
            ]),
          )
        else
          ...normal.map((w) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _NudgeCard(w: w, api: api, onAck: onChanged),
              )),
        const SizedBox(height: 18),
        _AskBox(api: api, childId: childId),
      ],
    );
  }

  Widget _moodTimeline() {
    return BondCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BondPal.pink.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.favorite_rounded,
                  color: BondPal.pink, size: 18),
            ),
            const SizedBox(width: 10),
            const Text('Mood check-ins',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: BondPal.dark)),
            const Spacer(),
            Text('${moods.length}d',
                style: const TextStyle(
                    fontSize: 11,
                    color: BondPal.muted,
                    fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: moods.map((p) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Container(
                      height: 16.0 + p.mood * 10.0,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            _moodColor(p.mood),
                            _moodColor(p.mood).withOpacity(0.7),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Last few weeks · taller & greener = happier',
              style: TextStyle(fontSize: 11, color: BondPal.muted)),
        ],
      ),
    );
  }
}

class _NudgeCard extends StatelessWidget {
  const _NudgeCard(
      {required this.w, required this.api, required this.onAck});
  final PsychiatristWarning w;
  final PsychiatristApi api;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    final sev = _sevColor(w.severity);
    return BondCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sev.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(_icon(w.patternKey), color: sev, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(w.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: BondPal.dark)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(w.message,
              style: const TextStyle(
                  fontSize: 13, color: BondPal.dark, height: 1.4)),
          if (w.conversationStarter.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BondPal.purpleFaint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: BondPal.purple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    w.conversationStarter,
                    style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        color: BondPal.purple,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
          ],
          if (w.suggestedAction.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lightbulb_outline_rounded,
                  size: 16, color: BondPal.teal),
              const SizedBox(width: 6),
              Expanded(
                child: Text(w.suggestedAction,
                    style: const TextStyle(
                        color: BondPal.teal,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ]),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                await api.acknowledge(w.id);
                onAck();
              },
              style: TextButton.styleFrom(
                foregroundColor: BondPal.purple,
                textStyle:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              child: const Text('Got it'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard(
      {required this.w, required this.api, required this.onAck});
  final PsychiatristWarning w;
  final PsychiatristApi api;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BondPal.danger.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BondPal.danger.withOpacity(0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: BondPal.danger.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: BondPal.danger,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.favorite_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(w.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: BondPal.danger)),
            ),
          ]),
          const SizedBox(height: 12),
          Text(w.message,
              style: const TextStyle(
                  fontSize: 13, color: BondPal.dark, height: 1.4)),
          if (w.conversationStarter.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(w.conversationStarter,
                style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    color: BondPal.dark,
                    fontSize: 13)),
          ],
          if (w.suggestedAction.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(w.suggestedAction,
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: BondPal.dark,
                    fontSize: 13)),
          ],
          const SizedBox(height: 12),
          const Text(
            'This is not a diagnosis. If you are ever worried about your '
            "child's safety, contact your pediatrician or local emergency / "
            'crisis line.',
            style: TextStyle(fontSize: 11, color: BondPal.muted, height: 1.3),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                await api.acknowledge(w.id);
                onAck();
              },
              style: TextButton.styleFrom(
                foregroundColor: BondPal.danger,
                textStyle: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 12),
              ),
              child: const Text('Understood'),
            ),
          ),
        ],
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
    setState(() {
      _busy = true;
      _answer = null;
    });
    final a = await widget.api.ask(widget.childId, q);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _answer = a;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BondPal.purpleFaint, Colors.white],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BondPal.purple.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: BondPal.purpleGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.support_agent_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Text('Ask about your child',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: BondPal.dark)),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            decoration: InputDecoration(
              hintText: 'e.g. How can I help with bedtime this week?',
              hintStyle: const TextStyle(
                  color: BondPal.muted, fontSize: 13),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: BondPal.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: BondPal.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: BondPal.purple.withOpacity(0.5)),
              ),
            ),
            minLines: 1,
            maxLines: 3,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _busy ? null : _ask,
              style: ElevatedButton.styleFrom(
                backgroundColor: BondPal.purple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded, size: 14),
              label: const Text('Ask',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
          if (_answer != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BondPal.border),
              ),
              child: Text(_answer!,
                  style: const TextStyle(
                      fontSize: 13, color: BondPal.dark, height: 1.4)),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// REPORTS TAB
// ─────────────────────────────────────────────────────────────────────────

class _ReportsTab extends StatelessWidget {
  const _ReportsTab(
      {required this.reports, required this.api, required this.onSeen});
  final List<PsychiatristReport> reports;
  final PsychiatristApi api;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return const BondEmptyState(
        emoji: '📋',
        title: 'No reports yet',
        hint: 'Tap refresh to generate a fresh wellbeing report.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: reports
          .map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ReportCard(r: r, api: api, onSeen: onSeen),
              ))
          .toList(),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(
      {required this.r, required this.api, required this.onSeen});
  final PsychiatristReport r;
  final PsychiatristApi api;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    return BondCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
        ),
        child: ExpansionTile(
          initiallyExpanded: !r.seenByParent,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 44, height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _scoreColor(r.wellbeingScore),
                  _darken(_scoreColor(r.wellbeingScore)),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Text(
              r.wellbeingScore?.toString() ?? '?',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800),
            ),
          ),
          title: Text(r.headline,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: BondPal.dark)),
          subtitle: Text('${_d(r.weekStart)} – ${_d(r.weekEnd)}',
              style: const TextStyle(
                  fontSize: 11, color: BondPal.muted)),
          children: [
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.strengths.isNotEmpty) ...[
                    const _ReportSectionLabel('What\'s going well',
                        color: BondPal.success),
                    for (final s in r.strengths)
                      _ReportRow(emoji: '💚', text: s.toString()),
                    const SizedBox(height: 10),
                  ],
                  if (r.themes.isNotEmpty) ...[
                    const _ReportSectionLabel('Gentle observations',
                        color: BondPal.amber),
                    for (final t in r.themes)
                      _ThemeRow(t: t as Map),
                    const SizedBox(height: 10),
                  ],
                  if (r.conversationStarters.isNotEmpty) ...[
                    const _ReportSectionLabel('Ways to bring it up',
                        color: BondPal.purple),
                    for (final c in r.conversationStarters)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(c.toString(),
                            style: const TextStyle(
                                fontStyle: FontStyle.italic,
                                color: BondPal.purple,
                                fontSize: 13)),
                      ),
                    const SizedBox(height: 10),
                  ],
                  if (r.actions.isNotEmpty) ...[
                    const _ReportSectionLabel('Small steps to try',
                        color: BondPal.teal),
                    for (final a in r.actions)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          const Icon(Icons.check_box_outline_blank_rounded,
                              size: 16, color: BondPal.teal),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(a.toString(),
                                style: const TextStyle(
                                    fontSize: 13, color: BondPal.dark)),
                          ),
                        ]),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: r.seenByParent
                          ? null
                          : () async {
                              await api.markReportSeen(r.id);
                              onSeen();
                            },
                      style: TextButton.styleFrom(
                        foregroundColor: BondPal.purple,
                        textStyle: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      child: Text(r.seenByParent ? 'Seen' : 'Mark as read'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportSectionLabel extends StatelessWidget {
  const _ReportSectionLabel(this.text, {required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 0.8,
          ),
        ),
      );
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.emoji, required this.text});
  final String emoji;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13, color: BondPal.dark, height: 1.4)),
          ),
        ]),
      );
}

class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.t});
  final Map t;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          margin: const EdgeInsets.only(top: 6, right: 8),
          width: 8, height: 8,
          decoration: BoxDecoration(
            color: _sevColor(t['severity'] as String?),
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                  fontSize: 13, color: BondPal.dark, height: 1.4),
              children: [
                TextSpan(
                    text: '${t['theme']}: ',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: t['detail'] as String? ?? ''),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────

String _d(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

Color _tierColor(String tier) {
  switch (tier) {
    case 'THRIVING':  return BondPal.success;
    case 'STEADY':    return BondPal.teal;
    case 'WATCH':     return BondPal.amber;
    case 'REACH_OUT': return BondPal.danger;
    default:          return BondPal.muted;
  }
}

Color _darken(Color c) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness * 0.78).clamp(0.0, 1.0)).toColor();
}

String _tierLabel(String tier) {
  switch (tier) {
    case 'THRIVING':  return 'Thriving';
    case 'STEADY':    return 'Steady';
    case 'WATCH':     return 'Worth a look';
    case 'REACH_OUT': return 'Time to check in';
    default:          return tier;
  }
}

Color _scoreColor(int? s) {
  if (s == null) return BondPal.muted;
  if (s >= 75)   return BondPal.success;
  if (s >= 55)   return BondPal.amber;
  return BondPal.danger;
}

Color _moodColor(int m) {
  switch (m) {
    case 5: return BondPal.success;
    case 4: return const Color(0xFF8BC34A);
    case 3: return BondPal.amber;
    case 2: return const Color(0xFFFF7043);
    default: return BondPal.danger;
  }
}

IconData _trendIcon(String? t) {
  switch (t) {
    case 'up':   return Icons.trending_up_rounded;
    case 'down': return Icons.trending_down_rounded;
    default:     return Icons.trending_flat_rounded;
  }
}

Color _trendColor(String? t) {
  switch (t) {
    case 'up':   return BondPal.success;
    case 'down': return BondPal.danger;
    default:     return BondPal.muted;
  }
}

Color _sevColor(String? sev) {
  switch (sev) {
    case 'HIGH':
    case 'CRITICAL': return BondPal.danger;
    case 'MEDIUM':   return BondPal.warning;
    case 'LOW':      return BondPal.amber;
    default:         return BondPal.purple;
  }
}

IconData _icon(String pk) {
  switch (pk) {
    case 'SLEEP_DISRUPTION':  return Icons.bedtime_rounded;
    case 'GAMING_DOMINANCE':  return Icons.sports_esports_rounded;
    case 'WITHDRAWAL':        return Icons.trending_down_rounded;
    case 'CONNECTION_DROP':   return Icons.favorite_border_rounded;
    case 'MOOD_DECLINE':      return Icons.sentiment_dissatisfied_rounded;
    case 'FRUSTRATION_RISE':  return Icons.lock_rounded;
    default:                  return Icons.info_outline_rounded;
  }
}
