import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/monitoring_service.dart';
import '../../widgets/skeleton.dart';
import 'widgets/common.dart';
import 'activity_history_screen.dart';

// ── palette ────────────────────────────────────────────────────────────────────
const _kPurple  = Color(0xFF7A5AF8);
const _kDark    = Color(0xFF2D1B69);
const _kMuted   = Color(0xFF9893B4);
const _kBg      = Color(0xFFF6F5FA);
const _kRed     = Color(0xFFE53E3E);

// ── helpers ────────────────────────────────────────────────────────────────────
String _fmtMin(int ms) {
  final m = (ms / 60000).round();
  if (m <= 0) return '0m';
  if (m < 60)  return '${m}m';
  final rem = m % 60;
  return rem == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h ${rem}m';
}

String _fmtHour(int h) {
  if (h == 0)   return '12A';
  if (h < 12)   return '${h}A';
  if (h == 12)  return '12P';
  return '${h - 12}P';
}

Color _categoryColor(String? cat) => switch ((cat ?? '').toLowerCase()) {
      'social'                    => const Color(0xFF4299E1),
      'games' || 'gaming'         => const Color(0xFFED8936),
      'entertainment' || 'video'  => const Color(0xFFE53E3E),
      'education' || 'learning'   => const Color(0xFF38A169),
      'productivity'              => const Color(0xFF805AD5),
      'communication'             => const Color(0xFF3182CE),
      _                           => _kPurple,
    };

// ── Screen ─────────────────────────────────────────────────────────────────────

class DeviceUsageScreen extends StatefulWidget {
  final String parentId;
  final String childName;

  const DeviceUsageScreen({
    super.key,
    required this.parentId,
    required this.childName,
  });

  @override
  State<DeviceUsageScreen> createState() => _DeviceUsageScreenState();
}

class _DeviceUsageScreenState extends State<DeviceUsageScreen> {
  final _svc = MonitoringService();

  DjangoDevice?        _device;
  TodaySummaryPayload? _summary;
  bool _loading = true;
  bool _syncing = false;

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
    final data = await _svc.fetchTodaySummary(dev.deviceId);
    if (!mounted) return;
    setState(() { _summary = data; _loading = false; });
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
                hasScrollBody: false,
                child: UsageSkeleton(),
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

  // ── header ─────────────────────────────────────────────────────────────────

  SliverToBoxAdapter _buildHeader() {
    final todayMs   = _summary?.todayScreenTime ?? 0;
    final label     = _summary?.usageLabel ?? '';
    final syncTs    = _summary?.lastUploadAt;
    final isOnline  = _device?.isOnline ?? false;

    return SliverToBoxAdapter(
      child: Stack(
        children: [
          Container(
            height: 200,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          // Decorative blobs
          Positioned(top: -40, right: -30,
              child: Container(width: 160, height: 160,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: Colors.white.withAlpha(12)))),
          Positioned(bottom: 0, left: 20,
              child: Container(width: 80, height: 80,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: Colors.white.withAlpha(8)))),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 36, height: 36,
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(28),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded,
                              size: 15, color: Colors.white),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Screen Time',
                                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900,
                                    color: Colors.white, letterSpacing: -0.5)),
                            Text(
                              widget.childName.isNotEmpty ? widget.childName : 'No device',
                              style: TextStyle(fontSize: 12,
                                  color: Colors.white.withAlpha(180),
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _sync,
                        child: Container(
                          width: 36, height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(28),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _syncing
                              ? const Padding(padding: EdgeInsets.all(8),
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.sync_rounded, size: 17, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Big time number
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_fmtMin(todayMs),
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900,
                              color: Colors.white, letterSpacing: -1.5, height: 1)),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (label.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(30),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(label.toUpperCase(),
                                    style: const TextStyle(fontSize: 10,
                                        fontWeight: FontWeight.w800, color: Colors.white,
                                        letterSpacing: 0.8)),
                              ),
                            const SizedBox(height: 4),
                            Row(children: [
                              Container(width: 6, height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isOnline
                                        ? const Color(0xFF68D391)
                                        : Colors.white.withAlpha(80),
                                  )),
                              const SizedBox(width: 5),
                              Text(
                                syncTs != null ? _fmtSyncTs(syncTs) : (isOnline ? 'Live' : 'Offline'),
                                style: TextStyle(fontSize: 11,
                                    color: Colors.white.withAlpha(180)),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtSyncTs(int epochMs) {
    final diff = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(epochMs));
    if (diff.inMinutes < 1)  return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }

  // ── body ───────────────────────────────────────────────────────────────────

  List<Widget> _buildBody() {
    if (_device == null) {
      return [_NoDeviceCard()];
    }
    if (_summary == null) {
      return [_NoDataCard()];
    }
    final s = _summary!;
    return [
      _buildCompareRow(s),
      const SizedBox(height: 20),
      _buildHourlyChart(s.hourlyData, s.peakHour),
      const SizedBox(height: 20),
      _buildWeeklyBars(s.weeklyData),
      const SizedBox(height: 20),
      if (s.categoryBreakdown.isNotEmpty) ...[
        _buildCategorySection(s.categoryBreakdown),
        const SizedBox(height: 20),
      ],
      if (s.topApps.isNotEmpty) ...[
        _buildTopAppsSection(s.topApps),
        const SizedBox(height: 20),
      ],
      if (s.insights.isNotEmpty) ...[
        _buildInsightsSection(s.insights),
        const SizedBox(height: 20),
      ],
      _buildBlockedCard(s.totalBlockedToday),
    ];
  }

  // ── compare row ────────────────────────────────────────────────────────────

  Widget _buildCompareRow(TodaySummaryPayload s) {
    final delta   = s.todayScreenTime - s.yesterdayScreenTime;
    final deltaUp = delta > 0;

    return Row(children: [
      Expanded(child: _SmallStatCard(
          label: 'Yesterday', value: _fmtMin(s.yesterdayScreenTime),
          icon: Icons.history_rounded, iconColor: _kMuted)),
      const SizedBox(width: 10),
      Expanded(child: _SmallStatCard(
          label: 'vs Yesterday',
          value: delta == 0 ? '—'
              : '${deltaUp ? '+' : ''}${_fmtMin(delta.abs())}',
          icon: deltaUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          iconColor: deltaUp ? _kRed : const Color(0xFF38A169))),
      const SizedBox(width: 10),
      Expanded(child: _SmallStatCard(
          label: 'Weekly avg', value: _fmtMin(s.weeklyAverage),
          icon: Icons.bar_chart_rounded, iconColor: _kPurple)),
    ]);
  }

  // ── hourly chart ───────────────────────────────────────────────────────────

  Widget _buildHourlyChart(List<HourlyBucket> hourly, int? peakHour) {
    return _SectionCard(
      title: 'Usage by Hour',
      trailing: peakHour != null
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 6, height: 6,
                  decoration: const BoxDecoration(color: _kPurple, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text('Peak ${_fmtHour(peakHour)}',
                  style: const TextStyle(fontSize: 11, color: _kMuted, fontWeight: FontWeight.w600)),
            ])
          : null,
      child: _HourlyBarChart(buckets: hourly, peakHour: peakHour),
    );
  }

  // ── weekly bars ────────────────────────────────────────────────────────────

  Widget _buildWeeklyBars(List<WeeklyDay> weekly) {
    return _SectionCard(
      title: '7-Day Overview',
      child: _WeeklyBarChart(days: weekly),
    );
  }

  // ── category breakdown ────────────────────────────────────────────────────

  Widget _buildCategorySection(List<CategoryBreakdown> cats) {
    return _SectionCard(
      title: 'By Category',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── stacked pill bar ──
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: cats.map((c) {
                  return Flexible(
                    flex: max(1, c.percent.round()),
                    child: Container(color: _categoryColor(c.category)),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // ── legend ──
          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: cats.map((c) {
              final color = _categoryColor(c.category);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8, height: 8,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    c.category,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                        color: _kDark),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${c.percent.toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 11, color: _kMuted),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── top apps ──────────────────────────────────────────────────────────────

  Widget _buildTopAppsSection(List<AppStat> apps) {
    final maxTime = apps.fold(0, (m, a) => max(m, a.time));

    return _SectionCard(
      title: 'Top Apps',
      child: Column(
        children: apps.take(8).toList().asMap().entries.map((e) {
          final i   = e.key;
          final app = e.value;
          final pct = maxTime > 0 ? app.time / maxTime : 0.0;
          final isLast = i == (apps.length > 8 ? 7 : apps.length - 1);

          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                AppIconView(iconBase64: app.icon, size: 40),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.name,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                          color: _kDark),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct.clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: _kPurple.withAlpha(18),
                      valueColor: const AlwaysStoppedAnimation<Color>(_kPurple),
                    ),
                  ),
                ])),
                const SizedBox(width: 12),
                Text(_fmtMin(app.time),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
                        color: _kDark)),
              ]),
            ),
            if (!isLast)
              Divider(height: 1, color: const Color(0xFFE8E6F0).withAlpha(150)),
          ]);
        }).toList(),
      ),
    );
  }

  // ── insights ──────────────────────────────────────────────────────────────

  Widget _buildInsightsSection(List<InsightItem> insights) {
    Color sevColor(String s) => switch (s) {
          'high'   => _kRed,
          'medium' => const Color(0xFFD69E2E),
          _        => _kPurple,
        };

    return _SectionCard(
      title: 'Insights',
      child: Column(
        children: insights.map((it) {
          final c = sevColor(it.severity);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(color: c.withAlpha(20),
                    borderRadius: BorderRadius.circular(9)),
                child: Icon(Icons.lightbulb_outline_rounded, color: c, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(it.text,
                    style: const TextStyle(fontSize: 13, color: _kDark, height: 1.4)),
              )),
            ]),
          );
        }).toList(),
      ),
    );
  }

  // ── blocked card ──────────────────────────────────────────────────────────

  Widget _buildBlockedCard(int blockedToday) {
    final pid       = _profile();
    final childName = widget.childName;
    return GestureDetector(
      onTap: pid == null ? null : () {
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ActivityHistoryScreen(
            parentId: pid,
            childName: childName,
          ),
        ));
      },
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _kRed.withAlpha(12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _kRed.withAlpha(40)),
        ),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: _kRed.withAlpha(22),
                borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.block_rounded, color: _kRed, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Blocked Attempts',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kDark)),
            const SizedBox(height: 2),
            Text('$blockedToday blocked today · tap to see full history',
                style: const TextStyle(fontSize: 12, color: _kMuted)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: _kMuted, size: 20),
        ]),
      ),
    );
  }

  String? _profile() => widget.parentId.isNotEmpty ? widget.parentId : null;
}

// ── Hourly bar chart ──────────────────────────────────────────────────────────

class _HourlyBarChart extends StatelessWidget {
  final List<HourlyBucket> buckets;
  final int? peakHour;

  const _HourlyBarChart({required this.buckets, this.peakHour});

  @override
  Widget build(BuildContext context) {
    final byHour  = {for (final b in buckets) b.hour: b};
    final maxMs   = buckets.fold(0, (m, b) => max(m, b.timeMs));
    final nowHour = DateTime.now().hour;

    return SizedBox(
      height: 120,
      child: LayoutBuilder(
        builder: (ctx, box) {
          final barW  = box.maxWidth / 24;
          final nowX  = nowHour * barW + barW / 2 - 0.5;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Bars row
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(24, (h) {
                  final b      = byHour[h];
                  final ms     = b?.timeMs ?? 0;
                  final pct    = maxMs > 0 ? ms / maxMs : 0.0;
                  final cat    = b?.topCategory;
                  final isPeak = h == peakHour;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                            height: ms == 0 ? 3 : (pct * 90).clamp(3.0, 90.0),
                            decoration: BoxDecoration(
                              color: isPeak
                                  ? _kPurple
                                  : (ms == 0
                                      ? const Color(0xFFE8E6F0)
                                      : _categoryColor(cat)),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (h % 4 == 0)
                            Text(_fmtHour(h),
                                style: const TextStyle(fontSize: 8, color: _kMuted))
                          else
                            const SizedBox(height: 9),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              // "Now" hairline
              Positioned(
                left: nowX,
                top: 0,
                bottom: 13,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 1),
                      decoration: BoxDecoration(
                        color: _kPurple,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Text('Now',
                          style: TextStyle(
                              fontSize: 6,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2)),
                    ),
                    Expanded(
                      child: Container(
                          width: 1,
                          color: _kPurple.withAlpha(55)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Weekly bar chart ──────────────────────────────────────────────────────────

class _WeeklyBarChart extends StatelessWidget {
  final List<WeeklyDay> days;
  const _WeeklyBarChart({required this.days});

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const SizedBox(height: 80,
          child: Center(child: Text('No weekly data', style: TextStyle(color: _kMuted))));
    }
    final maxMs = days.fold(0, (m, d) => max(m, d.screenTime));

    return SizedBox(
      height: 100,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map((d) {
          final pct     = maxMs > 0 ? d.screenTime / maxMs : 0.0;
          final isToday = d.isToday;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isToday)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Container(
                        width: 4, height: 4,
                        decoration: const BoxDecoration(
                            color: _kPurple, shape: BoxShape.circle),
                      ),
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOut,
                    height: d.screenTime == 0 ? 4 : (pct * 72).clamp(4.0, 72.0),
                    decoration: BoxDecoration(
                      gradient: isToday
                          ? const LinearGradient(
                              colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter)
                          : null,
                      color: isToday ? null : _kPurple.withAlpha(40),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(d.dayLabel,
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                          color: isToday ? _kPurple : _kMuted)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Shared sub-widgets ────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String  title;
  final Widget  child;
  final Widget? trailing;

  const _SectionCard({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 14, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kDark))),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _SmallStatCard extends StatelessWidget {
  final String   label;
  final String   value;
  final IconData icon;
  final Color    iconColor;

  const _SmallStatCard({required this.label, required this.value,
      required this.icon, required this.iconColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 14, offset: Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 30, height: 30,
            decoration: BoxDecoration(color: iconColor.withAlpha(18),
                borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: iconColor, size: 15)),
        const SizedBox(height: 10),
        Text(value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _kDark, height: 1),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 3),
        Text(label,
            style: const TextStyle(fontSize: 10, color: _kMuted),
            maxLines: 1, overflow: TextOverflow.ellipsis),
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
        Text('Link a child device to see screen time',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _kMuted)),
      ]),
    );
  }
}

class _NoDataCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: const Column(children: [
        Icon(Icons.bar_chart_rounded, size: 44, color: _kMuted),
        SizedBox(height: 12),
        Text('No data yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _kDark)),
        SizedBox(height: 6),
        Text('Pull down to refresh, or wait for the device to sync.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _kMuted)),
      ]),
    );
  }
}
