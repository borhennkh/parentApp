import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/monitoring_service.dart';
import 'widgets/common.dart';

// ── palette ────────────────────────────────────────────────────────────────────
const _kPurple  = Color(0xFF7A5AF8);
const _kDark    = Color(0xFF2D1B69);
const _kMuted   = Color(0xFF9893B4);
const _kBg      = Color(0xFFF6F5FA);
const _kRed     = Color(0xFFE53E3E);
const _kOrange  = Color(0xFFED8936);
const _kBlue    = Color(0xFF4299E1);

// ── date range enum ────────────────────────────────────────────────────────────
enum _Range { today, week, month }

extension _RangeX on _Range {
  String get label => switch (this) {
        _Range.today => 'Today',
        _Range.week  => '7 Days',
        _Range.month => '30 Days',
      };
  int get days => switch (this) {
        _Range.today => 1,
        _Range.week  => 7,
        _Range.month => 30,
      };
}

// ── helpers ────────────────────────────────────────────────────────────────────
String _reasonLabel(String reason) => switch (reason) {
      'PARENT_BLOCKED'        => 'Parent',
      'DAILY_BUDGET_REACHED'  => 'Budget',
      'OUTSIDE_ALLOWED_HOURS' => 'Hours',
      _                       => 'Blocked',
    };

Color _reasonColor(String reason) => switch (reason) {
      'PARENT_BLOCKED'        => _kRed,
      'DAILY_BUDGET_REACHED'  => _kOrange,
      'OUTSIDE_ALLOWED_HOURS' => _kBlue,
      _                       => _kMuted,
    };

String _dayHeader(int epochMs) {
  final dt  = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
  final now = DateTime.now();
  final today     = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  final day       = DateTime(dt.year, dt.month, dt.day);
  if (day == today)     return 'Today';
  if (day == yesterday) return 'Yesterday';
  const months   = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  const weekdays = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  final wd = weekdays[dt.weekday - 1];
  return '$wd, ${dt.day} ${months[dt.month - 1]}';
}

String _fmtTime(int epochMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
  final h  = dt.hour;
  final m  = dt.minute.toString().padLeft(2, '0');
  if (h == 0)   return '12:$m AM';
  if (h < 12)   return '$h:$m AM';
  if (h == 12)  return '12:$m PM';
  return '${h - 12}:$m PM';
}

List<({String header, List<BlockedAttemptRow> rows})> _groupByDay(
    List<BlockedAttemptRow> attempts) {
  final result = <({String header, List<BlockedAttemptRow> rows})>[];
  String? currentHeader;
  var currentRows = <BlockedAttemptRow>[];

  for (final a in attempts) {
    final h = _dayHeader(a.timestamp);
    if (h != currentHeader) {
      if (currentHeader != null) {
        result.add((header: currentHeader, rows: currentRows));
      }
      currentHeader = h;
      currentRows   = [];
    }
    currentRows.add(a);
  }
  if (currentHeader != null) {
    result.add((header: currentHeader, rows: currentRows));
  }
  return result;
}

// ── Screen ─────────────────────────────────────────────────────────────────────

class ActivityHistoryScreen extends StatefulWidget {
  final String parentId;
  final String childName;

  const ActivityHistoryScreen({
    super.key,
    required this.parentId,
    required this.childName,
  });

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen> {
  final _svc = MonitoringService();

  DjangoDevice?           _device;
  BlockedAttemptsPayload? _payload;
  bool _loading = true;
  bool _syncing = false;

  _Range _range = _Range.week;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final devices = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;
    DjangoDevice? dev;
    if (devices.isNotEmpty) {
      final name  = widget.childName.toLowerCase();
      final match = devices.where((d) => (d.childName ?? '').toLowerCase() == name);
      dev = match.isNotEmpty ? match.first : devices.first;
    }
    setState(() => _device = dev);
    await _reload();
  }

  Future<void> _reload() async {
    final dev = _device;
    if (dev == null) { setState(() => _loading = false); return; }
    setState(() => _loading = true);
    final data = await _svc.fetchBlockedAttempts(dev.deviceId, days: _range.days);
    if (!mounted) return;
    setState(() { _payload = data; _loading = false; });
  }

  Future<void> _sync() async {
    final dev = _device;
    if (dev == null || _syncing) return;
    setState(() => _syncing = true);
    HapticFeedback.lightImpact();
    await _svc.requestSync(dev.deviceId);
    await Future.delayed(const Duration(seconds: 3));
    await _reload();
    if (mounted) setState(() => _syncing = false);
  }

  List<BlockedAttemptRow> get _attempts => _payload?.attempts ?? [];

  String get _mostBlockedApp {
    if (_attempts.isEmpty) return '—';
    final counts = <String, int>{};
    for (final a in _attempts) {
      counts[a.appName] = (counts[a.appName] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: RefreshIndicator(
        color: _kPurple,
        onRefresh: _reload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            _buildHeader(),
            if (_loading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: _kPurple, strokeWidth: 2.5),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(_buildBody()),
                ),
              ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildHeader() {
    return SliverToBoxAdapter(
      child: Stack(
        children: [
          Container(
            height: 170,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFE53E3E), Color(0xFFC53030)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Positioned(top: -30, right: -20,
              child: Container(width: 130, height: 130,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: Colors.white.withAlpha(13)))),
          Positioned(bottom: 20, left: 30,
              child: Container(width: 70, height: 70,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: Colors.white.withAlpha(8)))),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 38, height: 38,
                      margin: const EdgeInsets.only(right: 12, top: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(28),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 16, color: Colors.white),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Blocked Attempts',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900,
                                color: Colors.white, letterSpacing: -0.5)),
                        const SizedBox(height: 4),
                        Text(
                          widget.childName.isNotEmpty ? widget.childName : 'No device linked',
                          style: TextStyle(fontSize: 13,
                              color: Colors.white.withAlpha(180),
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _sync,
                    child: Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(28),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: _syncing
                          ? const Padding(padding: EdgeInsets.all(9),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.sync_rounded, size: 18, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBody() {
    if (_device == null) return [_NoDeviceCard()];
    final groups = _groupByDay(_attempts);
    return [
      _buildStatsRow(),
      const SizedBox(height: 16),
      _buildRangeFilter(),
      const SizedBox(height: 20),
      if (_attempts.isEmpty)
        _EmptyState(range: _range)
      else
        ..._buildGroupedFeed(groups),
    ];
  }

  Widget _buildStatsRow() {
    final total    = _attempts.length;
    final isOnline = _device?.isOnline ?? false;
    return Row(
      children: [
        Expanded(child: _StatCard(icon: Icons.block_rounded,
            iconBg: _kRed.withAlpha(22), iconColor: _kRed,
            value: '$total', label: 'Blocked')),
        const SizedBox(width: 10),
        Expanded(child: _StatCard(icon: Icons.apps_rounded,
            iconBg: _kOrange.withAlpha(22), iconColor: _kOrange,
            value: _mostBlockedApp, label: 'Top blocked')),
        const SizedBox(width: 10),
        Expanded(child: _StatCard(
            icon: isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
            iconBg: (isOnline ? const Color(0xFF38A169) : _kMuted).withAlpha(22),
            iconColor: isOnline ? const Color(0xFF38A169) : _kMuted,
            value: isOnline ? 'Online' : 'Offline', label: 'Device')),
      ],
    );
  }

  Widget _buildRangeFilter() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x07000000), blurRadius: 10, offset: Offset(0, 3))]),
      child: Row(
        children: _Range.values.map((r) {
          final selected = r == _range;
          return Expanded(
            child: GestureDetector(
              onTap: () async {
                if (r == _range) return;
                HapticFeedback.selectionClick();
                setState(() => _range = r);
                await _reload();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? _kRed : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(r.label, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : _kMuted)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Widget> _buildGroupedFeed(
      List<({String header, List<BlockedAttemptRow> rows})> groups) {
    final widgets = <Widget>[];
    for (final group in groups) {
      widgets.add(_DayHeader(label: group.header, count: group.rows.length));
      widgets.add(const SizedBox(height: 8));
      widgets.add(_AttemptCard(rows: group.rows));
      widgets.add(const SizedBox(height: 14));
    }
    return widgets;
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color    iconBg;
  final Color    iconColor;
  final String   value;
  final String   label;

  const _StatCard({required this.icon, required this.iconBg,
      required this.iconColor, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 14, offset: Offset(0, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 32, height: 32,
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: iconColor, size: 16)),
        const SizedBox(height: 10),
        Text(value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kDark, height: 1),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 3),
        Text(label,
            style: const TextStyle(fontSize: 10, color: _kMuted),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _DayHeader extends StatelessWidget {
  final String label;
  final int    count;
  const _DayHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
          color: _kDark, letterSpacing: -0.1)),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: _kRed.withAlpha(18), borderRadius: BorderRadius.circular(8)),
        child: Text('$count', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _kRed)),
      ),
    ]);
  }
}

class _AttemptCard extends StatelessWidget {
  final List<BlockedAttemptRow> rows;
  const _AttemptCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 14, offset: Offset(0, 3))]),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: rows.asMap().entries.map((e) {
          final isLast = e.key == rows.length - 1;
          return Column(children: [
            _AttemptRow(row: e.value),
            if (!isLast)
              Divider(height: 1, indent: 66,
                  color: const Color(0xFFE4E6EB).withAlpha(180)),
          ]);
        }).toList(),
      ),
    );
  }
}

class _AttemptRow extends StatelessWidget {
  final BlockedAttemptRow row;
  const _AttemptRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final color = _reasonColor(row.reason);
    final label = _reasonLabel(row.reason);
    final time  = _fmtTime(row.timestamp);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Stack(children: [
          AppIconView(iconBase64: row.icon, size: 42),
          Positioned(right: 0, bottom: 0,
              child: Container(width: 14, height: 14,
                  decoration: BoxDecoration(color: _kRed, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5)),
                  child: const Icon(Icons.block_rounded, size: 8, color: Colors.white))),
        ]),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row.appName,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _kDark),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text(time, style: const TextStyle(fontSize: 12, color: _kMuted)),
        ])),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: color.withAlpha(18),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withAlpha(50)),
          ),
          child: Text(label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final _Range range;
  const _EmptyState({required this.range});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 12, offset: Offset(0, 3))]),
      child: Column(children: [
        Container(width: 64, height: 64,
            decoration: const BoxDecoration(color: Color(0xFFEDE9FF), shape: BoxShape.circle),
            child: const Icon(Icons.check_circle_outline_rounded, size: 32, color: _kPurple)),
        const SizedBox(height: 16),
        Text(
          range == _Range.today ? 'No blocks today'
              : 'No blocks in the last ${range.days} days',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kDark),
        ),
        const SizedBox(height: 8),
        const Text('Every app attempt was allowed.\nGreat behaviour!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _kMuted, height: 1.5)),
      ]),
    );
  }
}

class _NoDeviceCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: const Column(children: [
        Icon(Icons.devices_outlined, size: 44, color: _kMuted),
        SizedBox(height: 12),
        Text('No device linked',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _kDark)),
        SizedBox(height: 6),
        Text('Link a child device to see activity',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _kMuted)),
      ]),
    );
  }
}
