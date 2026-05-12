import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/monitoring_service.dart';
import '../../theme/app_colors.dart';
import 'widgets/blocked_timeline.dart';
import 'widgets/category_breakdown_card.dart';
import 'widgets/common.dart';
import 'widgets/hourly_chart.dart';
import 'widgets/insights_card.dart';
import 'widgets/range_toggle.dart';
import 'widgets/report_app_item.dart';
import 'widgets/usage_hero.dart';
import 'widgets/weekly_bars.dart';

/// Device Usage screen — READ-ONLY. Explains *behavior*; never controls apps.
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

class _DeviceUsageScreenState extends State<DeviceUsageScreen>
    with SingleTickerProviderStateMixin {
  final _svc = MonitoringService();

  DjangoDevice? _device;
  TodaySummaryPayload? _summary;
  bool _loading = true;
  bool _syncing = false;
  bool _showWeekly = false;

  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _bootstrap();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final list = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;
    DjangoDevice? sel;
    if (list.isNotEmpty) {
      final name = widget.childName.toLowerCase();
      final match = list.where((d) => (d.childName ?? '').toLowerCase() == name);
      sel = match.isNotEmpty ? match.first : list.first;
    }
    setState(() => _device = sel);
    await _reload();
  }

  Future<void> _reload({bool forceSync = true}) async {
    final dev = _device;
    if (dev == null) {
      setState(() => _loading = false);
      return;
    }

    final firstLoad = _summary == null;
    setState(() {
      if (firstLoad) _loading = true;
      _syncing = forceSync && !firstLoad;
    });
    _fadeCtrl.reset();

    // Snapshot the current ingest timestamp so we can detect when a forced
    // upload actually lands.
    final previousUpload = _summary?.lastUploadAt ?? 0;

    // Fire a SYNC_NOW request. The device agent picks it up within ~30s and
    // uploads fresh usage. If the network is down, the request fails silently
    // and we fall back to whatever the backend already has.
    if (forceSync) {
      unawaited(_svc.requestSync(dev.deviceId));
    }

    // Refresh device status (online / lastSeen) in parallel with summary.
    final deviceFuture = _svc.fetchDevices(widget.parentId);
    final summary = await _svc.fetchTodaySummary(dev.deviceId);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
    _fadeCtrl.forward();

    // Swap in the refreshed device record once it arrives.
    unawaited(deviceFuture.then((list) {
      if (!mounted) return;
      final updated = _matchDevice(list, dev.deviceId);
      if (updated != null) setState(() => _device = updated);
    }));

    // Background polling: up to ~36s, every 3s. Stops as soon as the ingest
    // timestamp advances past what we had before the sync request. Runs
    // detached so the pull-to-refresh Future can complete immediately.
    if (forceSync) {
      unawaited(_pollForFreshData(dev.deviceId, previousUpload));
    }
  }

  DjangoDevice? _matchDevice(List<DjangoDevice> list, String deviceId) {
    for (final d in list) {
      if (d.deviceId == deviceId) return d;
    }
    return null;
  }

  /// Returns a list of human-readable labels for permissions the kid has
  /// revoked on the device. Empty list → enforcement is healthy.
  List<String> _enforcementIssues(DjangoDevice? dev) {
    if (dev == null) return const [];
    final out = <String>[];
    if (dev.accessibilityEnabled == false) out.add('Accessibility');
    if (dev.usageAccessGranted == false) out.add('Usage Access');
    if (dev.batteryIgnored == false) out.add('Battery exemption');
    return out;
  }

  Future<void> _pollForFreshData(String deviceId, int previousUpload) async {
    for (var attempt = 0; attempt < 12; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted) return;
      final latest = await _svc.fetchTodaySummary(deviceId);
      if (!mounted) return;
      if (latest != null) {
        final advanced = (latest.lastUploadAt ?? 0) > previousUpload;
        if (advanced) {
          setState(() {
            _summary = latest;
            _syncing = false;
          });
          // Refresh device status so "Last seen" reflects the post-sync state.
          unawaited(_svc.fetchDevices(widget.parentId).then((list) {
            if (!mounted) return;
            final updated = _matchDevice(list, deviceId);
            if (updated != null) setState(() => _device = updated);
          }));
          return;
        }
      }
    }
    if (!mounted) return;
    setState(() => _syncing = false);

    // Sync timed out. Check device status to tell the parent *why*: offline
    // device vs. slow upload.
    final list = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;
    final updated = _matchDevice(list, deviceId);
    if (updated != null) setState(() => _device = updated);
    final offline = updated != null && !updated.isOnline;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      content: Text(
        offline
            ? "Device is offline — showing last known data"
            : "Sync took longer than expected — showing latest available data",
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightPurpleTint,
      appBar: AppBar(
        backgroundColor: AppColors.lightPurpleTint,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.childName.isNotEmpty ? widget.childName : 'Device usage',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 17,
                color: AppColors.primaryText,
              ),
            ),
            if (_device != null) _DeviceStatusLine(device: _device!),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: _syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: AppColors.deepPurple,
                        strokeWidth: 2.2,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              color: AppColors.deepPurple,
              tooltip: _syncing ? 'Syncing with device…' : 'Refresh',
              onPressed: (_loading || _syncing) ? null : _reload,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.deepPurple,
                strokeWidth: 2.5,
              ),
            )
          : _device == null
              ? const NoDeviceView()
              : FadeTransition(
                  opacity: _fadeAnim,
                  child: RefreshIndicator(
                    color: AppColors.deepPurple,
                    onRefresh: _reload,
                    child: _buildBody(),
                  ),
                ),
    );
  }

  Widget _buildBody() {
    final s = _summary;
    final enforcementIssues = _enforcementIssues(_device);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        if (enforcementIssues.isNotEmpty) ...[
          _EnforcementBanner(issues: enforcementIssues),
          const SizedBox(height: 14),
        ],
        UsageHero(summary: s, syncing: _syncing),
        const SizedBox(height: 14),
        RangeToggle(
          showWeekly: _showWeekly,
          onChanged: (v) => setState(() => _showWeekly = v),
        ),
        const SizedBox(height: 14),
        if (!_showWeekly) ...[
          HourlyChart(
            buckets: s?.hourlyData ?? const [],
            peakLabel: s?.peakHourLabel,
            firstUseTs: s?.firstUseTs,
            lastUseTs: s?.lastUseTs,
          ),
          const SizedBox(height: 14),
          if (s != null && s.categoryBreakdown.isNotEmpty) ...[
            CategoryBreakdownCard(breakdown: s.categoryBreakdown),
            const SizedBox(height: 14),
          ],
          if (s != null && s.topApps.isNotEmpty) ...[
            _TopAppsCard(summary: s),
            const SizedBox(height: 14),
          ],
        ] else ...[
          WeeklyBars(data: s?.weeklyData ?? const []),
          const SizedBox(height: 14),
          if (s != null && s.categoryBreakdown.isNotEmpty) ...[
            CategoryBreakdownCard(breakdown: s.categoryBreakdown),
            const SizedBox(height: 14),
          ],
        ],
        if (s != null && s.insights.isNotEmpty) ...[
          InsightsCard(insights: s.insights),
          const SizedBox(height: 14),
        ],
        BlockedTimeline(
          attempts: s?.recentBlockedAttempts ?? const [],
          totalAll: s?.totalBlockedAll ?? 0,
        ),
      ],
    );
  }
}

class _EnforcementBanner extends StatelessWidget {
  final List<String> issues;
  const _EnforcementBanner({required this.issues});

  String _message() {
    if (issues.length == 1) {
      if (issues.first == 'Battery exemption') {
        return 'Battery optimization is active — parental controls may pause in the background.';
      }
      return '${issues.first} is disabled on the device — enforcement is not active.';
    }
    return 'Several protections are disabled on the device: ${issues.join(", ")}.';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.softRed.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.softRed.withOpacity(0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.shield_outlined,
            size: 20,
            color: AppColors.softRed,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enforcement disabled on device',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.softRed,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _message(),
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: AppColors.primaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceStatusLine extends StatelessWidget {
  final DjangoDevice device;
  const _DeviceStatusLine({required this.device});

  String _relative(DateTime seen) {
    final diff = DateTime.now().difference(seen);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final online = device.isOnline;
    String label;
    if (online) {
      label = 'Online';
    } else {
      final raw = device.lastSeen;
      DateTime? seen;
      if (raw != null && raw.isNotEmpty) {
        seen = DateTime.tryParse(raw)?.toLocal();
      }
      label = seen != null ? 'Last seen ${_relative(seen)}' : 'Offline';
    }

    final color = online ? const Color(0xFF43A047) : AppColors.secondaryText;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.15,
              fontFeatures: kNumFeatures,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopAppsCard extends StatelessWidget {
  final TodaySummaryPayload summary;

  const _TopAppsCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final apps = summary.topApps;
    final maxTime = apps.fold<int>(0, (acc, a) => math.max(acc, a.time));

    return SectionCard(
      title: 'Top apps today',
      child: Column(
        children: apps.asMap().entries.map((entry) {
          final i = entry.key;
          final app = entry.value;
          final frac = maxTime > 0 ? app.time / maxTime : 0.0;
          final isLast = i == apps.length - 1;

          return Column(
            children: [
              ReportAppItem(
                appName: app.name,
                iconBase64: app.icon,
                timeMs: app.time,
                progress: frac,
                animationDelayMs: i * 60,
                sessionCount: app.sessionCount,
                longestSessionMs: app.longestSessionMs,
              ),
              if (!isLast)
                Divider(height: 1, color: AppColors.border.withOpacity(0.6)),
            ],
          );
        }).toList(),
      ),
    );
  }
}
