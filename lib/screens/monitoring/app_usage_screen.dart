import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/monitoring_service.dart';
import '../../theme/app_colors.dart';
import 'widgets/app_control_item.dart';
import 'widgets/app_state_sheets.dart';
import 'widgets/block_decision_sheet.dart';
import 'widgets/common.dart';
import 'widgets/routines_strip.dart';

/// App Usage — INTERACTIVE control dashboard. Parents see what's used, who
/// dominates the day, and block/unblock quickly (per app or per category).
/// Reports live in a separate screen; nothing here mirrors that insight view.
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
    _searchCtrl.dispose();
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

  Future<void> _reload() async {
    final dev = _device;
    if (dev == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    _fadeCtrl.reset();
    // Routines + app detail pulled in parallel — neither depends on the other
    // and both are small responses, so the wait is whichever finishes last.
    final results = await Future.wait([
      _svc.fetchAppUsageDetail(dev.deviceId),
      _svc.fetchRoutines(dev.deviceId),
    ]);
    if (!mounted) return;
    setState(() {
      _detail = results[0] as AppUsageDetailPayload?;
      _routines = (results[1] as List<Routine>);
      _loading = false;
    });
    _fadeCtrl.forward();
  }

  // ── Routine handlers (Layer 3) ─────────────────────────────────────────

  /// Build the rules payload for "save current state as routine" — every
  /// non-Allowed app on the device becomes a rule. Apps that are already
  /// Allowed don't need to be stored (they'll be reset by the full-state
  /// apply on the server).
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not apply routine.')),
      );
      return;
    }
    // Full state change on the server — pull a fresh snapshot rather than
    // try to patch individual rows. Cleaner and guarantees we're showing
    // whatever the server actually committed.
    await _reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Applied "${r.name}"'),
        duration: const Duration(seconds: 2),
      ),
    );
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save routine.')),
      );
      return;
    }
    // Merge-or-replace locally so the strip updates without a round-trip.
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
  }

  Future<void> _onManageRoutines() async {
    await showManageRoutinesSheet(
      context,
      routines: _routines,
      onDelete: (r) async {
        final dev = _device;
        if (dev == null) return;
        final ok = await _svc.deleteRoutine(
          deviceId: dev.deviceId,
          routineId: r.id,
        );
        if (!mounted) return;
        if (ok) {
          setState(() {
            _routines = _routines.where((x) => x.id != r.id).toList();
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not delete routine.')),
          );
        }
      },
    );
  }

  /// Layer 2 entry point for changing an app's state. Opens the State Picker,
  /// then routes into the state-specific sub-sheet (reason / set-limits) and
  /// fans out the necessary backend calls (BLOCK/UNBLOCK + upsertLimit/
  /// clearLimit). All transitions are atomic from the user's perspective: the
  /// togglingPkg lock is only set once the parent has fully committed.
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
      // Allowed: light confirmation only when leaving Blocked, mirroring
      // Layer 1. Going from Limited → Allowed is a small change so we skip
      // the prompt and just commit.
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save change. Is the server running?')),
      );
    }
    setState(() => _togglingPkg = '');
  }

  /// Issues whatever sequence of backend writes is needed to land on [to]
  /// from [from]. Returns true only if every required call succeeded — a
  /// partial failure surfaces a snack and leaves the optimistic UI alone.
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
    // Drop limit row first when leaving LIMITED so a half-applied transition
    // can't leave the device thinking "still limited".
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
      // If the app is currently blocked, lift the block so the limit can take
      // effect. Order matters: UNBLOCK first, then upsert the limit.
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
          return a.copyWith(
            isBlocked: false,
            state: 'ALLOWED',
            blockReason: '',
            clearLimit: true,
          );
        case AppState.blocked:
          return a.copyWith(
            isBlocked: true,
            state: 'BLOCKED',
            blockReason: reason,
            clearLimit: true,
          );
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

  /// Block or unblock every app in a category at once. Optimistic update:
  /// we patch state locally after each command resolves. Any individual
  /// failure surfaces as a snack; the rest keep going so one bad command
  /// doesn't stall the batch.
  Future<void> _bulkToggleCategory(String category, bool block) async {
    final dev = _device;
    final detail = _detail;
    if (dev == null || detail == null) return;
    if (_bulkingCategory.isNotEmpty) return;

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Future<bool> _confirmBulk(String category, bool block, int count) async {
    final verb = block ? 'Block' : 'Unblock';
    final color = block ? AppColors.softRed : kAllowedGreen;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('$verb all $category apps?'),
        content: Text(
          block
              ? 'This will block $count apps in $category. You can undo anytime.'
              : 'This will unblock $count apps in $category.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(verb),
          ),
        ],
      ),
    );
    return res == true;
  }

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
    final apps = _detail?.apps ?? const [];
    if (apps.isEmpty) {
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
            style: TextStyle(
              fontSize: 13,
              color: AppColors.secondaryText,
              height: 1.4,
            ),
          ),
        ],
      );
    }

    final children = <Widget>[
      _PremiumSummary(apps: apps),
      const SizedBox(height: 14),
      // Routines strip: sits above the app list so switching rule sets is
      // one tap from the parent's primary working surface. Hidden while
      // searching — once the parent has narrowed focus, the strip would
      // steal space from their results.
      if (_query.isEmpty) ...[
        RoutinesStrip(
          routines: _routines,
          applyingRoutineId:
              _applyingRoutineId.isEmpty ? null : _applyingRoutineId,
          onSaveCurrent: _onSaveCurrentRoutine,
          onManage: _onManageRoutines,
          onApply: _onApplyRoutine,
        ),
        const SizedBox(height: 14),
      ],
      _SearchField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
      ),
      const SizedBox(height: 20),
    ];

    // Most Used (top 3 by time). Hidden while searching — user has already
    // narrowed focus, so the hero would distract.
    if (_query.isEmpty) {
      final topUsed = [...apps]
        ..sort((a, b) => b.timeMs.compareTo(a.timeMs));
      final top = topUsed.where((a) => a.timeMs > 0).take(3).toList();
      if (top.isNotEmpty) {
        children.addAll([
          const _SectionLabel(
              label: 'MOST USED TODAY',
              icon: Icons.local_fire_department_rounded),
          const SizedBox(height: 10),
          _MostUsedCard(
            apps: top,
            togglingPackage: _togglingPkg,
            disabled: _bulkingCategory.isNotEmpty,
            onTapState: _changeState,
          ),
          const SizedBox(height: 24),
        ]);
      }
    }

    final filtered = _query.isEmpty
        ? apps
        : apps
            .where((a) =>
                a.appName.toLowerCase().contains(_query) ||
                a.category.toLowerCase().contains(_query))
            .toList();

    if (filtered.isEmpty) {
      children.addAll([
        const SizedBox(height: 40),
        const Icon(Icons.search_off_rounded,
            size: 40, color: AppColors.secondaryText),
        const SizedBox(height: 12),
        Text(
          'No apps match "$_query"',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
      ]);
    } else {
      final groups = <String, List<AppUsageEntry>>{};
      for (final a in filtered) {
        groups.putIfAbsent(a.category, () => []).add(a);
      }

      if (_query.isEmpty) {
        children.addAll([
          const _SectionLabel(
              label: 'BY CATEGORY', icon: Icons.category_rounded),
          const SizedBox(height: 10),
        ]);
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
            disabled: _bulkingCategory == cat,
            onTapState: _changeState,
          ),
          const SizedBox(height: 22),
        ]);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: children,
    );
  }
}

// ---- Summary tiles ---------------------------------------------------------

class _PremiumSummary extends StatelessWidget {
  final List<AppUsageEntry> apps;

  const _PremiumSummary({required this.apps});

  @override
  Widget build(BuildContext context) {
    final total = apps.length;
    final blocked = apps.where((a) => a.isBlocked).length;
    final allowed = total - blocked;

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
            label: 'Allowed',
            value: '$allowed',
            icon: Icons.check_circle_rounded,
            accent: kAllowedGreen,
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
          BoxShadow(
              color: AppColors.shadowLight,
              blurRadius: 10,
              offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.13),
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

// ---- Search ---------------------------------------------------------------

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
          BoxShadow(
              color: AppColors.shadowLight,
              blurRadius: 8,
              offset: Offset(0, 2)),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 14, color: AppColors.primaryText),
        decoration: InputDecoration(
          hintText: 'Search apps or categories',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: AppColors.secondaryText,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.secondaryText,
            size: 20,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded,
                      size: 18, color: AppColors.secondaryText),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
      ),
    );
  }
}

// ---- Section label (outside-card header) ----------------------------------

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

// ---- Most used today ------------------------------------------------------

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
          BoxShadow(
              color: AppColors.shadowLight,
              blurRadius: 14,
              offset: Offset(0, 4)),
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
                    color: AppColors.border.withOpacity(0.55),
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
            ? AppColors.deepPurple.withOpacity(0.72)
            : AppColors.deepPurple.withOpacity(0.5);

    void handleTap() {
      HapticFeedback.lightImpact();
      onTapState(app);
    }

    return InkWell(
      onTap: (disabled || toggling) ? null : handleTap,
      splashColor: AppColors.deepPurple.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: rankColor.withOpacity(0.12),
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
                      color: muted
                          ? AppColors.secondaryText
                          : AppColors.primaryText,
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
                  if (state == AppState.blocked &&
                      app.blockReason.isNotEmpty) ...[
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
                        color: AppColors.border.withOpacity(0.6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: v.clamp(0.0, 1.0),
                            child: Container(
                              color: muted
                                  ? AppColors.secondaryText.withOpacity(0.35)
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

// ---- Category header & card ----------------------------------------------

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
              color: meta.color.withOpacity(0.13),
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
              color: AppColors.border.withOpacity(0.6),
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
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.deepPurple,
              ),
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
                Icon(Icons.check_circle_rounded,
                    size: 16, color: kAllowedGreen),
                SizedBox(width: 10),
                Text('Unblock all', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final List<AppUsageEntry> apps;
  final String togglingPackage;
  final bool disabled;
  final Future<void> Function(AppUsageEntry) onTapState;

  const _CategoryCard({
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
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: AppColors.shadowLight,
              blurRadius: 10,
              offset: Offset(0, 3)),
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
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 70,
                    color: AppColors.border.withOpacity(0.5),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
