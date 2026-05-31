import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/monitoring_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/skeleton.dart';
import 'widgets/app_control_item.dart';
import 'widgets/app_state_sheets.dart';
import 'widgets/block_decision_sheet.dart';
import 'widgets/common.dart';
import 'widgets/routines_strip.dart';
import 'screen_time_screen.dart';

// ── Filter / sort enums ──────────────────────────────────────────────────────

enum _FilterTab { all, blocked, limited, allowed }

enum _SortMode { mostUsed, alphabetical, status }

// ── Template mode definitions ────────────────────────────────────────────────

class _TemplateDef {
  final String name;
  final String emoji;
  final String subtitle;
  final Color color;
  // category name → 'BLOCKED' | 'LIMITED'. Missing = ALLOWED (server resets).
  final Map<String, String> categoryRules;

  const _TemplateDef({
    required this.name,
    required this.emoji,
    required this.subtitle,
    required this.color,
    required this.categoryRules,
  });
}

const _kTemplates = [
  _TemplateDef(
    name: 'Study',
    emoji: '📚',
    subtitle: 'Games & social blocked',
    color: Color(0xFF4CAF50),
    categoryRules: {
      'Games': 'BLOCKED',
      'Social': 'BLOCKED',
      'Entertainment': 'BLOCKED',
    },
  ),
  _TemplateDef(
    name: 'Bedtime',
    emoji: '🌙',
    subtitle: 'Only calls allowed',
    color: Color(0xFF3F51B5),
    categoryRules: {
      'Games': 'BLOCKED',
      'Social': 'BLOCKED',
      'Entertainment': 'BLOCKED',
      'Education': 'BLOCKED',
      'Other': 'BLOCKED',
    },
  ),
  _TemplateDef(
    name: 'Free Time',
    emoji: '🎉',
    subtitle: 'No restrictions',
    color: Color(0xFFFF9800),
    categoryRules: {},
  ),
  _TemplateDef(
    name: 'Family',
    emoji: '👨‍👩‍👧',
    subtitle: 'Games & entertainment off',
    color: Color(0xFFE91E63),
    categoryRules: {
      'Games': 'BLOCKED',
      'Entertainment': 'BLOCKED',
    },
  ),
  _TemplateDef(
    name: 'School',
    emoji: '🏫',
    subtitle: 'Education only',
    color: Color(0xFF9C27B0),
    categoryRules: {
      'Games': 'BLOCKED',
      'Social': 'BLOCKED',
      'Entertainment': 'BLOCKED',
      'Other': 'BLOCKED',
    },
  ),
];

// ── Screen ───────────────────────────────────────────────────────────────────

/// App Usage — interactive control dashboard. Parents see what's installed,
/// block/limit per app, apply quick-mode templates, and manage saved routines.
class AppUsageScreen extends StatefulWidget {
  final String parentId;
  final String childName;

  const AppUsageScreen({
    super.key,
    required this.parentId,
    required this.childName,
  });

  @override
  State<AppUsageScreen> createState() => _AppUsageScreenState();
}

class _AppUsageScreenState extends State<AppUsageScreen>
    with SingleTickerProviderStateMixin {
  final _svc = MonitoringService();
  final _searchCtrl = TextEditingController();

  DjangoDevice? _device;
  AppUsageDetailPayload? _detail;
  bool _loading = true;
  String _togglingPkg = '';
  String _bulkingCategory = '';
  String _query = '';
  List<Routine> _routines = const [];
  String _applyingRoutineId = '';
  bool _applyingTemplate = false;

  _FilterTab _activeFilter = _FilterTab.all;
  _SortMode _sortMode = _SortMode.mostUsed;

  String? _feedbackMsg;
  bool _feedbackIsError = false;
  Timer? _feedbackTimer;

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
    _feedbackTimer?.cancel();
    _fadeCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Data loading ──────────────────────────────────────────────────────────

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

  Future<void> _reload() async {
    final dev = _device;
    if (dev == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    _fadeCtrl.reset();
    final results = await Future.wait([
      _svc.fetchAppUsageDetail(dev.deviceId),
      _svc.fetchRoutines(dev.deviceId),
    ]);
    if (!mounted) return;
    setState(() {
      _detail = results[0] as AppUsageDetailPayload?;
      _routines = results[1] as List<Routine>;
      _loading = false;
    });
    _fadeCtrl.forward();
  }

  // ── Optimistic full-state update ─────────────────────────────────────────

  /// Immediately patches `_detail` to reflect [rules] without waiting for the
  /// child device to process the BLOCK/UNBLOCK commands. The server accepted
  /// the rules so the parent should see the intended state right away — the
  /// child's processing is async (30-second poll) and shouldn't delay feedback.
  void _optimisticApplyRules(List<Map<String, dynamic>> rules) {
    if (_detail == null) return;
    final ruleMap = <String, String>{};
    for (final r in rules) {
      final pkg = r['package_name'] as String? ?? '';
      final state = (r['state'] as String? ?? 'ALLOWED').toUpperCase();
      if (pkg.isNotEmpty) ruleMap[pkg] = state;
    }
    final updated = _detail!.apps.map((a) {
      final newState = ruleMap[a.packageName];
      if (newState == null) {
        // Not in rules → full-state reset to ALLOWED
        return a.copyWith(isBlocked: false, state: 'ALLOWED', blockReason: '', clearLimit: true);
      }
      if (newState == 'BLOCKED') {
        return a.copyWith(isBlocked: true, state: 'BLOCKED', clearLimit: true);
      }
      if (newState == 'LIMITED') {
        final rule = rules.firstWhere((r) => r['package_name'] == a.packageName, orElse: () => {});
        return a.copyWith(
          isBlocked: false,
          state: 'LIMITED',
          blockReason: '',
          limitMinutes: rule['daily_minutes'] as int?,
          allowedStartHour: rule['allowed_start_hour'] as int?,
          allowedEndHour: rule['allowed_end_hour'] as int?,
        );
      }
      return a.copyWith(isBlocked: false, state: 'ALLOWED', blockReason: '', clearLimit: true);
    }).toList();
    setState(() => _detail = AppUsageDetailPayload(apps: updated));
  }

  // ── Feedback banner ───────────────────────────────────────────────────────

  void _showFeedback(String msg, {bool isError = false}) {
    _feedbackTimer?.cancel();
    setState(() {
      _feedbackMsg = msg;
      _feedbackIsError = isError;
    });
    _feedbackTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _feedbackMsg = null);
    });
  }

  // ── Template modes ────────────────────────────────────────────────────────

  List<Map<String, dynamic>> _generateTemplateRules(_TemplateDef t) {
    if (t.categoryRules.isEmpty) return [];
    final rules = <Map<String, dynamic>>[];
    for (final app in _detail?.apps ?? const <AppUsageEntry>[]) {
      final state = t.categoryRules[app.category];
      if (state == null) continue;
      rules.add({
        'package_name': app.packageName,
        'app_name': app.appName,
        'state': state,
      });
    }
    return rules;
  }

  Future<void> _applyTemplate(_TemplateDef t) async {
    final dev = _device;
    if (dev == null || _applyingTemplate) return;

    final ok = await ConfirmSheet.show(
      context,
      icon: Icons.tune_rounded,
      iconColor: t.color,
      title: 'Apply ${t.emoji} ${t.name}?',
      description: '${t.subtitle}. This overwrites current restrictions.',
      confirmLabel: 'Apply',
      confirmColor: t.color,
    );
    if (!mounted || !ok) return;

    HapticFeedback.mediumImpact();
    setState(() => _applyingTemplate = true);
    final rules = _generateTemplateRules(t);
    final success = await _svc.applyRules(deviceId: dev.deviceId, rules: rules);
    if (!mounted) return;
    setState(() => _applyingTemplate = false);
    if (!success) {
      _showFeedback('Could not apply ${t.name} mode.', isError: true);
      return;
    }
    _optimisticApplyRules(rules);
    _showFeedback('${t.emoji} ${t.name} mode applied!');
  }

  // ── Routine handlers ──────────────────────────────────────────────────────

  List<Map<String, dynamic>> _snapshotCurrentRules() {
    final apps = _detail?.apps ?? const <AppUsageEntry>[];
    final rules = <Map<String, dynamic>>[];
    for (final a in apps) {
      final state = appStateOf(a);
      if (state == AppState.allowed) continue;
      final rule = <String, dynamic>{
        'package_name': a.packageName,
        'app_name': a.appName,
        'state': state == AppState.blocked ? 'BLOCKED' : 'LIMITED',
      };
      if (state == AppState.blocked) {
        if (a.blockReason.isNotEmpty) rule['reason'] = a.blockReason;
      } else {
        if (a.limitMinutes != null) rule['daily_minutes'] = a.limitMinutes;
        if (a.allowedStartHour != null) rule['allowed_start_hour'] = a.allowedStartHour;
        if (a.allowedEndHour != null) rule['allowed_end_hour'] = a.allowedEndHour;
      }
      rules.add(rule);
    }
    return rules;
  }

  Future<void> _onApplyRoutine(Routine r) async {
    final dev = _device;
    if (dev == null || _applyingRoutineId.isNotEmpty) return;
    final ok = await showApplyRoutineSheet(
      context,
      routineName: r.name,
      childName: widget.childName,
      ruleCount: r.rules.length,
    );
    if (!mounted || !ok) return;

    setState(() => _applyingRoutineId = r.id);
    final success = await _svc.applyRoutine(
      deviceId: dev.deviceId,
      routineId: r.id,
    );
    if (!mounted) return;
    setState(() => _applyingRoutineId = '');
    if (!success) {
      _showFeedback('Could not apply routine.', isError: true);
      return;
    }
    _optimisticApplyRules(r.rules.cast<Map<String, dynamic>>());
    _showFeedback('Applied "${r.name}"');
  }

  Future<void> _onSaveCurrentRoutine() async {
    final dev = _device;
    if (dev == null) return;
    final rules = _snapshotCurrentRules();
    final name = await showSaveRoutineSheet(context, ruleCount: rules.length);
    if (!mounted || name == null || name.isEmpty) return;

    final saved = await _svc.upsertRoutine(
      deviceId: dev.deviceId,
      name: name,
      rules: rules,
    );
    if (!mounted) return;
    if (saved == null) {
      _showFeedback('Could not save routine.', isError: true);
      return;
    }
    setState(() {
      final i = _routines.indexWhere((r) => r.id == saved.id);
      final next = List<Routine>.from(_routines);
      if (i >= 0) {
        next[i] = saved;
      } else {
        next.add(saved);
        next.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }
      _routines = next;
    });
    _showFeedback('Routine "$name" saved!');
  }

  Future<void> _onDeleteRoutine(Routine r) async {
    final dev = _device;
    if (dev == null) return;
    final ok = await ConfirmSheet.show(
      context,
      icon: Icons.delete_outline_rounded,
      iconColor: AppColors.softRed,
      title: 'Delete "${r.name}"?',
      description: 'This routine will be removed. Applied rules stay as-is.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!mounted || !ok) return;
    final success = await _svc.deleteRoutine(deviceId: dev.deviceId, routineId: r.id);
    if (!mounted) return;
    if (success) {
      setState(() => _routines = _routines.where((x) => x.id != r.id).toList());
      _showFeedback('Routine deleted.');
    } else {
      _showFeedback('Could not delete routine.', isError: true);
    }
  }

  // ── Per-app state change ──────────────────────────────────────────────────

  Future<void> _changeState(AppUsageEntry app) async {
    final dev = _device;
    if (dev == null || _togglingPkg == app.packageName) return;

    final current = appStateOf(app);
    final picked = await showStatePickerSheet(
      context,
      appName: app.appName,
      childName: widget.childName,
      current: current,
    );
    if (!mounted) return;
    if (picked == null || picked == current) return;

    String reason = '';
    LimitConfig? limitConfig;
    if (picked == AppState.blocked) {
      final r = await showBlockReasonSheet(
        context,
        appName: app.appName,
        childName: widget.childName,
      );
      if (!mounted) return;
      if (r == null) return;
      reason = r;
    } else if (picked == AppState.limited) {
      final cfg = await showSetLimitsSheet(
        context,
        appName: app.appName,
        childName: widget.childName,
        initialMinutes: app.limitMinutes,
        initialStartHour: app.allowedStartHour,
        initialEndHour: app.allowedEndHour,
      );
      if (!mounted) return;
      if (cfg == null || cfg.isEmpty) return;
      limitConfig = cfg;
    } else {
      if (current == AppState.blocked) {
        final ok = await showUnblockConfirmSheet(
          context,
          appName: app.appName,
          childName: widget.childName,
          priorReason: app.blockReason,
        );
        if (!mounted) return;
        if (!ok) return;
      }
    }

    setState(() => _togglingPkg = app.packageName);
    final ok = await _commitStateChange(
      dev: dev,
      app: app,
      from: current,
      to: picked,
      reason: reason,
      limit: limitConfig,
    );
    if (!mounted) return;
    if (ok && _detail != null) {
      _patchAppState(
        packageName: app.packageName,
        to: picked,
        reason: reason,
        limit: limitConfig,
      );
    } else if (!ok) {
      _showFeedback('Could not save change. Is the server running?', isError: true);
    }
    setState(() => _togglingPkg = '');
  }

  // ── Quick swipe actions ───────────────────────────────────────────────────

  Future<void> _quickBlock(AppUsageEntry app) async {
    final dev = _device;
    if (dev == null || _togglingPkg == app.packageName) return;
    final current = appStateOf(app);
    if (current == AppState.blocked) return;

    setState(() => _togglingPkg = app.packageName);
    bool ok = true;
    if (current == AppState.limited) {
      ok = await _svc.clearLimit(deviceId: dev.deviceId, packageName: app.packageName);
    }
    if (ok) {
      ok = await _svc.createCommand(
        deviceId: dev.deviceId,
        type: 'BLOCK',
        packageName: app.packageName,
        appName: app.appName,
      );
    }
    if (!mounted) return;
    if (ok) {
      _patchAppState(packageName: app.packageName, to: AppState.blocked, reason: '', limit: null);
      _showFeedback('${app.appName} blocked');
    } else {
      _showFeedback('Could not block ${app.appName}', isError: true);
    }
    setState(() => _togglingPkg = '');
  }

  Future<void> _quickUnblock(AppUsageEntry app) async {
    final dev = _device;
    if (dev == null || _togglingPkg == app.packageName) return;
    if (appStateOf(app) != AppState.blocked) return;

    setState(() => _togglingPkg = app.packageName);
    final ok = await _svc.createCommand(
      deviceId: dev.deviceId,
      type: 'UNBLOCK',
      packageName: app.packageName,
      appName: app.appName,
    );
    if (!mounted) return;
    if (ok) {
      _patchAppState(packageName: app.packageName, to: AppState.allowed, reason: '', limit: null);
      _showFeedback('${app.appName} unblocked');
    } else {
      _showFeedback('Could not unblock ${app.appName}', isError: true);
    }
    setState(() => _togglingPkg = '');
  }

  Future<bool> _commitStateChange({
    required DjangoDevice dev,
    required AppUsageEntry app,
    required AppState from,
    required AppState to,
    required String reason,
    LimitConfig? limit,
  }) async {
    final svc = _svc;
    bool ok = true;
    if (from == AppState.limited && to != AppState.limited) {
      ok = ok && await svc.clearLimit(
        deviceId: dev.deviceId,
        packageName: app.packageName,
      );
    }
    if (to == AppState.allowed) {
      if (from == AppState.blocked) {
        ok = ok && await svc.createCommand(
          deviceId: dev.deviceId,
          type: 'UNBLOCK',
          packageName: app.packageName,
          appName: app.appName,
        );
      }
    } else if (to == AppState.blocked) {
      ok = ok && await svc.createCommand(
        deviceId: dev.deviceId,
        type: 'BLOCK',
        packageName: app.packageName,
        appName: app.appName,
        reason: reason,
      );
    } else if (to == AppState.limited) {
      if (from == AppState.blocked) {
        ok = ok && await svc.createCommand(
          deviceId: dev.deviceId,
          type: 'UNBLOCK',
          packageName: app.packageName,
          appName: app.appName,
        );
      }
      ok = ok && await svc.upsertLimit(
        deviceId: dev.deviceId,
        packageName: app.packageName,
        appName: app.appName,
        dailyMinutes: limit?.dailyMinutes,
        allowedStartHour: limit?.allowedStartHour,
        allowedEndHour: limit?.allowedEndHour,
      );
    }
    return ok;
  }

  void _patchAppState({
    required String packageName,
    required AppState to,
    required String reason,
    LimitConfig? limit,
  }) {
    final updated = _detail!.apps.map((a) {
      if (a.packageName != packageName) return a;
      switch (to) {
        case AppState.allowed:
          return a.copyWith(isBlocked: false, state: 'ALLOWED', blockReason: '', clearLimit: true);
        case AppState.blocked:
          return a.copyWith(isBlocked: true, state: 'BLOCKED', blockReason: reason, clearLimit: true);
        case AppState.limited:
          return a.copyWith(
            isBlocked: false,
            state: 'LIMITED',
            blockReason: '',
            limitMinutes: limit?.dailyMinutes,
            allowedStartHour: limit?.allowedStartHour,
            allowedEndHour: limit?.allowedEndHour,
          );
      }
    }).toList();
    setState(() => _detail = AppUsageDetailPayload(apps: updated));
  }

  // ── Bulk category toggle ──────────────────────────────────────────────────

  Future<void> _bulkToggleCategory(String category, bool block) async {
    final dev = _device;
    final detail = _detail;
    if (dev == null || detail == null || _bulkingCategory.isNotEmpty) return;

    final targets = detail.apps
        .where((a) => a.category == category && a.isBlocked != block)
        .toList();
    if (targets.isEmpty) return;

    final confirmed = await _confirmBulk(category, block, targets.length);
    if (!confirmed) return;

    HapticFeedback.mediumImpact();
    setState(() => _bulkingCategory = category);

    int failures = 0;
    var mutated = List<AppUsageEntry>.from(detail.apps);
    for (final app in targets) {
      final ok = await _svc.createCommand(
        deviceId: dev.deviceId,
        type: block ? 'BLOCK' : 'UNBLOCK',
        packageName: app.packageName,
        appName: app.appName,
      );
      if (!mounted) return;
      if (ok) {
        final i = mutated.indexWhere((x) => x.packageName == app.packageName);
        if (i >= 0) {
          mutated[i] = mutated[i].copyWith(
            isBlocked: block,
            state: block ? 'BLOCKED' : 'ALLOWED',
          );
        }
        setState(() => _detail = AppUsageDetailPayload(apps: mutated));
      } else {
        failures++;
      }
    }

    if (!mounted) return;
    setState(() => _bulkingCategory = '');
    final verb = block ? 'blocked' : 'unblocked';
    final msg = failures == 0
        ? '${targets.length} $category apps $verb'
        : '${targets.length - failures} $verb, $failures failed';
    _showFeedback(msg, isError: failures > 0);
  }

  Future<bool> _confirmBulk(String category, bool block, int count) async {
    final verb = block ? 'Block' : 'Unblock';
    final color = block ? AppColors.softRed : kAllowedGreen;
    return ConfirmSheet.show(
      context,
      icon: block ? Icons.block_rounded : Icons.check_circle_outline_rounded,
      iconColor: color,
      title: '$verb all $category apps?',
      description: block
          ? 'This will block $count apps in $category. You can undo anytime.'
          : 'This will unblock $count apps in $category.',
      confirmLabel: verb,
      confirmColor: color,
      isDestructive: block,
    );
  }

  // ── Filter & sort ─────────────────────────────────────────────────────────

  List<AppUsageEntry> _applyFilterAndSort(List<AppUsageEntry> apps) {
    var result = _query.isEmpty
        ? List<AppUsageEntry>.from(apps)
        : apps
            .where((a) =>
                a.appName.toLowerCase().contains(_query) ||
                a.category.toLowerCase().contains(_query))
            .toList();

    switch (_activeFilter) {
      case _FilterTab.blocked:
        result = result.where((a) => a.state == 'BLOCKED').toList();
      case _FilterTab.limited:
        result = result.where((a) => a.state == 'LIMITED').toList();
      case _FilterTab.allowed:
        result = result.where((a) => a.state == 'ALLOWED').toList();
      case _FilterTab.all:
        break;
    }

    switch (_sortMode) {
      case _SortMode.mostUsed:
        result.sort((a, b) => b.timeMs.compareTo(a.timeMs));
      case _SortMode.alphabetical:
        result.sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
      case _SortMode.status:
        int order(String s) => s == 'BLOCKED' ? 0 : s == 'LIMITED' ? 1 : 2;
        result.sort((a, b) => order(a.state).compareTo(order(b.state)));
    }

    return result;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightPurpleTint,
      appBar: AppBar(
        backgroundColor: AppColors.lightPurpleTint,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          widget.childName.isNotEmpty ? widget.childName : 'App usage',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            letterSpacing: -0.2,
            color: AppColors.primaryText,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.refresh_rounded),
              color: AppColors.deepPurple,
              onPressed: _loading ? null : _reload,
            ),
          ),
        ],
      ),
      body: _loading
          ? const ControlsSkeleton()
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
    final allApps = _detail?.apps ?? const <AppUsageEntry>[];

    if (allApps.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(40),
        children: const [
          SizedBox(height: 40),
          Icon(Icons.apps_rounded, size: 40, color: AppColors.secondaryText),
          SizedBox(height: 12),
          Text(
            'No apps found yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Make sure the child device is online and has synced at least once.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.secondaryText, height: 1.4),
          ),
        ],
      );
    }

    final children = <Widget>[
      _buildFeedbackBanner(),
      _ScreenTimeCard(
        parentId: widget.parentId,
        childName: widget.childName,
        device: _device,
        onTap: () {
          if (_device == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ScreenTimeScreen(
                parentId: widget.parentId,
                childName: widget.childName,
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      _PremiumSummary(apps: allApps),
      const SizedBox(height: 16),
      if (_query.isEmpty) ...[
        _buildTemplateSection(),
        _buildRoutinesSection(),
      ],
      _SearchField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
      ),
      const SizedBox(height: 12),
      _buildFilterBar(allApps),
      const SizedBox(height: 16),
    ];

    final filtered = _applyFilterAndSort(allApps);

    final bool useDefaultView = _activeFilter == _FilterTab.all &&
        _query.isEmpty &&
        _sortMode == _SortMode.mostUsed;

    if (filtered.isEmpty) {
      children.addAll([
        const SizedBox(height: 40),
        const Icon(Icons.search_off_rounded, size: 40, color: AppColors.secondaryText),
        const SizedBox(height: 12),
        Text(
          _query.isNotEmpty ? 'No apps match "$_query"' : 'No apps in this category',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
      ]);
    } else if (useDefaultView) {
      // ── Default: Most Used + grouped by category ──
      final top = ([...allApps]..sort((a, b) => b.timeMs.compareTo(a.timeMs)))
          .where((a) => a.timeMs > 0)
          .take(3)
          .toList();
      if (top.isNotEmpty) {
        children.addAll([
          const _SectionLabel(label: 'MOST USED TODAY', icon: Icons.local_fire_department_rounded),
          const SizedBox(height: 10),
          _MostUsedCard(
            apps: top,
            togglingPackage: _togglingPkg,
            disabled: _bulkingCategory.isNotEmpty || _applyingTemplate,
            onTapState: _changeState,
          ),
          const SizedBox(height: 24),
        ]);
      }

      children.addAll([
        const _SectionLabel(label: 'BY CATEGORY', icon: Icons.category_rounded),
        const SizedBox(height: 10),
      ]);

      final groups = <String, List<AppUsageEntry>>{};
      for (final a in allApps) {
        groups.putIfAbsent(a.category, () => []).add(a);
      }
      for (final cat in CategoryMeta.order) {
        final list = groups[cat];
        if (list == null || list.isEmpty) continue;
        final anyUnblocked = list.any((a) => !a.isBlocked);
        final anyBlocked = list.any((a) => a.isBlocked);
        children.addAll([
          _CategoryHeader(
            label: cat,
            count: list.length,
            totalMs: list.fold<int>(0, (acc, a) => acc + a.timeMs),
            busy: _bulkingCategory == cat,
            canBlockAll: anyUnblocked,
            canUnblockAll: anyBlocked,
            onBulk: (block) => _bulkToggleCategory(cat, block),
          ),
          const SizedBox(height: 10),
          _CategoryCard(
            apps: list,
            togglingPackage: _togglingPkg,
            disabled: _bulkingCategory == cat || _applyingTemplate,
            onTapState: _changeState,
            onQuickBlock: _quickBlock,
            onQuickUnblock: _quickUnblock,
          ),
          const SizedBox(height: 22),
        ]);
      }
    } else {
      // ── Filtered / sorted flat list ──
      children.add(_buildFlatList(filtered));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: children,
    );
  }

  // ── Section builders ──────────────────────────────────────────────────────

  Widget _buildFeedbackBanner() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: _feedbackMsg == null
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(_feedbackMsg),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _feedbackIsError
                    ? AppColors.softRed.withAlpha(30)
                    : const Color(0xFF4CAF50).withAlpha(30),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _feedbackIsError
                      ? AppColors.softRed.withAlpha(76)
                      : const Color(0xFF4CAF50).withAlpha(76),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _feedbackIsError
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 16,
                    color: _feedbackIsError ? AppColors.softRed : const Color(0xFF4CAF50),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _feedbackMsg!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _feedbackIsError ? AppColors.softRed : const Color(0xFF388E3C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildTemplateSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLabel(label: 'QUICK MODES', icon: Icons.bolt_rounded),
        const SizedBox(height: 10),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _kTemplates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final t = _kTemplates[i];
              return _TemplateModeCard(
                template: t,
                busy: _applyingTemplate,
                onTap: () => _applyTemplate(t),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildRoutinesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLabel(label: 'SAVED ROUTINES', icon: Icons.auto_awesome_rounded),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _routines.isEmpty
                            ? 'No saved routines yet'
                            : '${_routines.length} routine${_routines.length == 1 ? '' : 's'}',
                        style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _onSaveCurrentRoutine,
                      icon: const Icon(Icons.add_rounded, size: 15),
                      label: const Text('Save current'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.deepPurple,
                        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                    ),
                  ],
                ),
              ),
              if (_routines.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Text(
                    'Tap "Save current" to snapshot today\'s rules and re-apply in one tap later.',
                    style: TextStyle(fontSize: 12, color: AppColors.secondaryText, height: 1.4),
                  ),
                )
              else ...[
                const Divider(height: 1, color: AppColors.border),
                ..._routines.asMap().entries.map((e) {
                  final r = e.value;
                  final isLast = e.key == _routines.length - 1;
                  return Column(
                    children: [
                      _RoutineListRow(
                        routine: r,
                        applying: _applyingRoutineId == r.id,
                        onApply: () => _onApplyRoutine(r),
                        onDelete: () => _onDeleteRoutine(r),
                      ),
                      if (!isLast)
                        const Divider(height: 1, indent: 56, color: AppColors.border),
                    ],
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildFilterBar(List<AppUsageEntry> allApps) {
    final blockedCount = allApps.where((a) => a.state == 'BLOCKED').length;
    final limitedCount = allApps.where((a) => a.state == 'LIMITED').length;
    final allowedCount = allApps.where((a) => a.state == 'ALLOWED').length;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  count: allApps.length,
                  active: _activeFilter == _FilterTab.all,
                  onTap: () => setState(() => _activeFilter = _FilterTab.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Blocked',
                  count: blockedCount,
                  active: _activeFilter == _FilterTab.blocked,
                  color: AppColors.softRed,
                  onTap: () => setState(() => _activeFilter = _FilterTab.blocked),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Limited',
                  count: limitedCount,
                  active: _activeFilter == _FilterTab.limited,
                  color: const Color(0xFFFF9800),
                  onTap: () => setState(() => _activeFilter = _FilterTab.limited),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Allowed',
                  count: allowedCount,
                  active: _activeFilter == _FilterTab.allowed,
                  color: kAllowedGreen,
                  onTap: () => setState(() => _activeFilter = _FilterTab.allowed),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<_SortMode>(
          tooltip: 'Sort',
          position: PopupMenuPosition.under,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          initialValue: _sortMode,
          onSelected: (m) => setState(() => _sortMode = m),
          icon: const Icon(Icons.sort_rounded, size: 20, color: AppColors.deepPurple),
          itemBuilder: (_) => [
            _sortMenuItem(_SortMode.mostUsed, 'Most Used', Icons.local_fire_department_rounded),
            _sortMenuItem(_SortMode.alphabetical, 'A–Z', Icons.sort_by_alpha_rounded),
            _sortMenuItem(_SortMode.status, 'Status', Icons.shield_rounded),
          ],
        ),
      ],
    );
  }

  PopupMenuItem<_SortMode> _sortMenuItem(_SortMode m, String label, IconData icon) {
    final selected = _sortMode == m;
    return PopupMenuItem(
      value: m,
      child: Row(
        children: [
          Icon(icon, size: 16, color: selected ? AppColors.deepPurple : AppColors.secondaryText),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.deepPurple : AppColors.primaryText,
            ),
          ),
          if (selected) ...[
            const Spacer(),
            const Icon(Icons.check_rounded, size: 16, color: AppColors.deepPurple),
          ],
        ],
      ),
    );
  }

  Widget _buildFlatList(List<AppUsageEntry> apps) {
    final maxTime = apps.fold<int>(0, (acc, a) => math.max(acc, a.timeMs));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: apps.asMap().entries.map((e) {
            final app = e.value;
            final frac = maxTime > 0 ? app.timeMs / maxTime : 0.0;
            final isLast = e.key == apps.length - 1;
            return Column(
              children: [
                AppControlItem(
                  app: app,
                  progress: frac,
                  toggling: _togglingPkg == app.packageName,
                  disabled: _bulkingCategory.isNotEmpty || _applyingTemplate,
                  onTapState: _changeState,
                  onQuickBlock: _quickBlock,
                  onQuickUnblock: _quickUnblock,
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 70,
                    color: AppColors.border.withAlpha(127),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ── Summary tiles ─────────────────────────────────────────────────────────────

class _PremiumSummary extends StatelessWidget {
  final List<AppUsageEntry> apps;

  const _PremiumSummary({required this.apps});

  @override
  Widget build(BuildContext context) {
    final total = apps.length;
    final blocked = apps.where((a) => a.state == 'BLOCKED').length;
    final limited = apps.where((a) => a.state == 'LIMITED').length;

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Apps',
            value: '$total',
            icon: Icons.apps_rounded,
            accent: AppColors.deepPurple,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'Blocked',
            value: '$blocked',
            icon: Icons.block_rounded,
            accent: AppColors.softRed,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'Limited',
            value: '$limited',
            icon: Icons.timer_outlined,
            accent: const Color(0xFFFF9800),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: accent.withAlpha(33),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: accent),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: accent,
              letterSpacing: -0.6,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryText,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Template mode card ────────────────────────────────────────────────────────

class _TemplateModeCard extends StatelessWidget {
  final _TemplateDef template;
  final bool busy;
  final VoidCallback onTap;

  const _TemplateModeCard({
    required this.template,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap();
            },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: busy ? 0.5 : 1.0,
        child: Container(
          width: 106,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: template.color.withAlpha(23),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: template.color.withAlpha(64)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(template.emoji, style: const TextStyle(fontSize: 22, height: 1.2)),
              const SizedBox(height: 4),
              Text(
                template.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: template.color,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                template.subtitle,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: template.color.withAlpha(178),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Routine list row ──────────────────────────────────────────────────────────

class _RoutineListRow extends StatelessWidget {
  final Routine routine;
  final bool applying;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  const _RoutineListRow({
    required this.routine,
    required this.applying,
    required this.onApply,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.deepPurple.withAlpha(25),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.deepPurple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  routine.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
                Text(
                  '${routine.rules.length} rule${routine.rules.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          if (applying)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.deepPurple),
            )
          else ...[
            TextButton(
              onPressed: onApply,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.deepPurple,
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              child: const Text('Apply'),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.softRed),
              onPressed: onDelete,
              tooltip: 'Delete routine',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }
}

// ── Filter chip ───────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool active;
  final Color? color;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.active,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.deepPurple;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? accent.withAlpha(30) : AppColors.cardWhite,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? accent : AppColors.border,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? accent : AppColors.secondaryText,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: active ? accent.withAlpha(38) : AppColors.border.withAlpha(153),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: active ? accent : AppColors.secondaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Search ────────────────────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 14, color: AppColors.primaryText),
        decoration: InputDecoration(
          hintText: 'Search apps or categories',
          hintStyle: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.secondaryText, size: 20),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.secondaryText),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
      ),
    );
  }
}

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  final IconData icon;

  const _SectionLabel({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.secondaryText),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.secondaryText,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Most Used Today ───────────────────────────────────────────────────────────

class _MostUsedCard extends StatelessWidget {
  final List<AppUsageEntry> apps;
  final String togglingPackage;
  final bool disabled;
  final Future<void> Function(AppUsageEntry) onTapState;

  const _MostUsedCard({
    required this.apps,
    required this.togglingPackage,
    required this.disabled,
    required this.onTapState,
  });

  @override
  Widget build(BuildContext context) {
    final maxTime = apps.fold<int>(0, (acc, a) => math.max(acc, a.timeMs));

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: apps.asMap().entries.map((e) {
            final rank = e.key + 1;
            final app = e.value;
            final frac = maxTime > 0 ? app.timeMs / maxTime : 0.0;
            final isLast = e.key == apps.length - 1;
            return Column(
              children: [
                _MostUsedRow(
                  rank: rank,
                  app: app,
                  progress: frac,
                  toggling: togglingPackage == app.packageName,
                  disabled: disabled,
                  onTapState: onTapState,
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                    color: AppColors.border.withAlpha(140),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _MostUsedRow extends StatelessWidget {
  final int rank;
  final AppUsageEntry app;
  final double progress;
  final bool toggling;
  final bool disabled;
  final Future<void> Function(AppUsageEntry) onTapState;

  const _MostUsedRow({
    required this.rank,
    required this.app,
    required this.progress,
    required this.toggling,
    required this.disabled,
    required this.onTapState,
  });

  @override
  Widget build(BuildContext context) {
    final state = appStateOf(app);
    final muted = state != AppState.allowed;
    final rankColor = rank == 1
        ? AppColors.deepPurple
        : rank == 2
            ? AppColors.deepPurple.withAlpha(184)
            : AppColors.deepPurple.withAlpha(127);

    void handleTap() {
      HapticFeedback.lightImpact();
      onTapState(app);
    }

    return InkWell(
      onTap: (disabled || toggling) ? null : handleTap,
      splashColor: AppColors.deepPurple.withAlpha(13),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: rankColor.withAlpha(30),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: rankColor,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            AppIconView(iconBase64: app.icon, size: 46, muted: muted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.appName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: muted ? AppColors.secondaryText : AppColors.primaryText,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${app.category} · ${fmtMs(app.timeMs)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  if (state == AppState.blocked && app.blockReason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    BlockReasonCaption(reason: app.blockReason),
                  ] else if (state == AppState.limited) ...[
                    const SizedBox(height: 4),
                    LimitCaption(
                      dailyMinutes: app.limitMinutes,
                      allowedStartHour: app.allowedStartHour,
                      allowedEndHour: app.allowedEndHour,
                      todayUsageMs: app.timeMs,
                    ),
                  ],
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Container(
                        height: 6,
                        color: AppColors.border.withAlpha(153),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: v.clamp(0.0, 1.0),
                            child: Container(
                              color: muted
                                  ? AppColors.secondaryText.withAlpha(89)
                                  : AppColors.deepPurple,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StateActionPill(
              state: state,
              loading: toggling,
              disabled: disabled,
              onTap: handleTap,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Category header & card ────────────────────────────────────────────────────

class _CategoryHeader extends StatelessWidget {
  final String label;
  final int count;
  final int totalMs;
  final bool busy;
  final bool canBlockAll;
  final bool canUnblockAll;
  final ValueChanged<bool> onBulk;

  const _CategoryHeader({
    required this.label,
    required this.count,
    required this.totalMs,
    required this.busy,
    required this.canBlockAll,
    required this.canUnblockAll,
    required this.onBulk,
  });

  @override
  Widget build(BuildContext context) {
    final meta = CategoryMeta.of(label);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: meta.color.withAlpha(33),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(meta.icon, size: 17, color: meta.color),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: meta.color,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
            decoration: BoxDecoration(
              color: AppColors.border.withAlpha(153),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          const Spacer(),
          if (busy)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.deepPurple),
            )
          else ...[
            if (totalMs > 0)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  fmtMs(totalMs),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            _BulkMenu(
              canBlockAll: canBlockAll,
              canUnblockAll: canUnblockAll,
              onBulk: onBulk,
            ),
          ],
        ],
      ),
    );
  }
}

class _BulkMenu extends StatelessWidget {
  final bool canBlockAll;
  final bool canUnblockAll;
  final ValueChanged<bool> onBulk;

  const _BulkMenu({
    required this.canBlockAll,
    required this.canUnblockAll,
    required this.onBulk,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = canBlockAll || canUnblockAll;
    return PopupMenuButton<String>(
      enabled: enabled,
      tooltip: 'Bulk actions',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      icon: Icon(
        Icons.more_horiz_rounded,
        size: 20,
        color: enabled ? AppColors.deepPurple : AppColors.secondaryText,
      ),
      onSelected: (v) => onBulk(v == 'block'),
      itemBuilder: (_) => [
        if (canBlockAll)
          const PopupMenuItem(
            value: 'block',
            child: Row(
              children: [
                Icon(Icons.block_rounded, size: 16, color: AppColors.softRed),
                SizedBox(width: 10),
                Text('Block all', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
        if (canUnblockAll)
          const PopupMenuItem(
            value: 'unblock',
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 16, color: kAllowedGreen),
                SizedBox(width: 10),
                Text('Unblock all', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
      ],
    );
  }
}

// ── Screen Time entry card ────────────────────────────────────────────────────

class _ScreenTimeCard extends StatefulWidget {
  final String parentId;
  final String childName;
  final DjangoDevice? device;
  final VoidCallback onTap;

  const _ScreenTimeCard({
    required this.parentId,
    required this.childName,
    required this.device,
    required this.onTap,
  });

  @override
  State<_ScreenTimeCard> createState() => _ScreenTimeCardState();
}

class _ScreenTimeCardState extends State<_ScreenTimeCard> {
  final _svc = MonitoringService();
  DeviceSchedule? _schedule;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_ScreenTimeCard old) {
    super.didUpdateWidget(old);
    if (old.device?.deviceId != widget.device?.deviceId) _load();
  }

  Future<void> _load() async {
    final dev = widget.device;
    if (dev == null) { setState(() => _loaded = true); return; }
    final s = await _svc.fetchDeviceSchedule(dev.deviceId);
    if (mounted) setState(() { _schedule = s; _loaded = true; });
  }

  @override
  Widget build(BuildContext context) {
    final s = _schedule;
    final parts = <String>[];
    if (s != null && s.hasDailyLimit)  parts.add('${_fmtMinutes(s.dailyMinutes!)}/day');
    if (s != null && s.hasActiveHours) {
      parts.add('${_fmtHour(s.allowedStartHour!)}–${_fmtHour(s.allowedEndHour!)}');
    }
    final hasSchedule = parts.isNotEmpty;
    final summary = hasSchedule ? parts.join(' · ') : 'No limits set';

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7A5AF8).withAlpha(60),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(28),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.timer_outlined, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Screen Time Schedule',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _loaded ? summary : '...',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withAlpha(200),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (hasSchedule)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF38A169).withAlpha(50),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF38A169).withAlpha(120)),
                ),
                child: const Text(
                  'Active',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF68D391),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded,
                color: Colors.white.withAlpha(180), size: 20),
          ],
        ),
      ),
    );
  }

  String _fmtMinutes(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String _fmtHour(int h) {
    if (h == 0)  return '12 AM';
    if (h < 12)  return '$h AM';
    if (h == 12) return '12 PM';
    if (h == 24) return '12 AM';
    return '${h - 12} PM';
  }
}

class _CategoryCard extends StatelessWidget {
  final List<AppUsageEntry> apps;
  final String togglingPackage;
  final bool disabled;
  final Future<void> Function(AppUsageEntry) onTapState;
  final Future<void> Function(AppUsageEntry)? onQuickBlock;
  final Future<void> Function(AppUsageEntry)? onQuickUnblock;

  const _CategoryCard({
    required this.apps,
    required this.togglingPackage,
    required this.disabled,
    required this.onTapState,
    this.onQuickBlock,
    this.onQuickUnblock,
  });

  @override
  Widget build(BuildContext context) {
    final maxTime = apps.fold<int>(0, (acc, a) => math.max(acc, a.timeMs));

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: apps.asMap().entries.map((e) {
            final i = e.key;
            final app = e.value;
            final frac = maxTime > 0 ? app.timeMs / maxTime : 0.0;
            final isLast = i == apps.length - 1;
            return Column(
              children: [
                AppControlItem(
                  app: app,
                  progress: frac,
                  toggling: togglingPackage == app.packageName,
                  disabled: disabled,
                  onTapState: onTapState,
                  onQuickBlock: onQuickBlock,
                  onQuickUnblock: onQuickUnblock,
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 70,
                    color: AppColors.border.withAlpha(127),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
