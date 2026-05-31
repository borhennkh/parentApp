import 'dart:math' show max;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/skeleton.dart';
import '../widgets/toast.dart';
import '../services/monitoring_service.dart';
import '../services/story_ai_service.dart';
import '../models/child_profile.dart';
import '../features/bonding/widgets/bond_snapshot_card.dart';
import 'login_screen.dart';
import 'home/setup_state_home.dart';
import 'monitoring/widgets/common.dart' show AppIconView;
import 'child_profile/add_child_profile_screen.dart';
import 'child_profile/link_device_screen.dart';
import 'monitoring/app_usage_screen.dart';
import 'monitoring/device_usage_screen.dart';
import 'daily_config_screen.dart';

// ─── palette ─────────────────────────────────────────────────────────────────
const _kPurple      = Color(0xFF7A5AF8);
const _kDarkTitle   = Color(0xFF2D1B69);
const _kMuted       = Color(0xFF9893B4);
const _kBorder      = Color(0xFFE8E6F0);
const _kPurpleFaint = Color(0xFFEDE9FF);

// ─── top-level helpers ────────────────────────────────────────────────────────
String _fmtMin(int ms) {
  final m = (ms / 60000).round();
  if (m <= 0) return '0m';
  if (m < 60) return '${m}m';
  final rem = m % 60;
  return rem == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h ${rem}m';
}

String _fmtSyncTime(int? epochMs) {
  if (epochMs == null) return 'Not synced';
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  final h = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return 'Synced $h:$min';
}

Color _usageLabelColor(String label) => switch (label.toLowerCase()) {
      'extreme' || 'heavy' => const Color(0xFFE53E3E),
      'moderate'           => const Color(0xFFD69E2E),
      'light'              => const Color(0xFF38A169),
      _                    => _kMuted,
    };

Color _severityColor(String s) => switch (s) {
      'high'   => const Color(0xFFE53E3E),
      'medium' => const Color(0xFFD69E2E),
      _        => _kPurple,
    };

Color _categoryColor(String cat) => switch (cat.toLowerCase()) {
      'social'                => const Color(0xFF4299E1),
      'games' || 'gaming'     => const Color(0xFFED8936),
      'education'             => const Color(0xFF48BB78),
      'entertainment'         => const Color(0xFF9F7AEA),
      'productivity'          => const Color(0xFF38B2AC),
      'communication'         => const Color(0xFF0BC5EA),
      _                       => _kMuted,
    };

IconData _insightIcon(String key) => switch (key) {
      'warning' || 'alert' => Icons.warning_amber_rounded,
      'trending_up'        => Icons.trending_up_rounded,
      'trending_down'      => Icons.trending_down_rounded,
      'block'              => Icons.block_rounded,
      'schedule' || 'time' => Icons.schedule_rounded,
      'check'              => Icons.check_circle_outline_rounded,
      'star'               => Icons.star_outline_rounded,
      _                    => Icons.lightbulb_outline_rounded,
    };

// ─── widget ───────────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> parentProfile;
  final int activeChildIndex;
  final void Function(int) onChildChanged;
  final void Function(Map<String, dynamic>)? onProfileChanged;

  const HomeScreen({
    super.key,
    required this.parentProfile,
    required this.activeChildIndex,
    required this.onChildChanged,
    this.onProfileChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final _authService       = AuthService();
  final _monitoringService = MonitoringService();
  final _storyService      = StoryAiService();
  bool _isLoading = false;

  late Map<String, dynamic> _profile;

  // setup → dashboard transition
  late final AnimationController _transitionController;
  late final Animation<double> _transitionFade;
  bool _showDashboard = false;

  // dashboard data
  DjangoDevice? _device;
  TodaySummaryPayload? _summary;
  Map<String, dynamic>? _latestSession;
  bool _loadingDashboard = true;
  bool _locking = false;

  // content fade-in after load
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  // hero counter count-up
  late final AnimationController _counterCtrl;
  int _counterTarget = 0;

  // online status pulse ring
  late final AnimationController _pulseCtrl;

  // ── lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _profile = Map<String, dynamic>.from(widget.parentProfile);
    final rawChildren = widget.parentProfile['children'];
    _profile['children'] = rawChildren is List ? List<dynamic>.from(rawChildren) : <dynamic>[];

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _transitionFade = CurvedAnimation(parent: _transitionController, curve: Curves.easeInOut);

    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    _counterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _showDashboard = _hasLinkedDevice;
    if (_hasLinkedDevice) {
      _bootstrapDashboard();
    } else {
      _loadingDashboard = false;
    }
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.activeChildIndex != widget.activeChildIndex) {
      _bootstrapDashboard();
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _fadeCtrl.dispose();
    _counterCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── data bootstrap ─────────────────────────────────────────────────────────

  Future<void> _bootstrapDashboard() async {
    final pid = _profile['id'] as String?;
    if (pid == null || !mounted) return;

    final children = _profile['children'] as List<dynamic>? ?? [];
    final safeIdx  = widget.activeChildIndex.clamp(0, children.isEmpty ? 0 : children.length - 1);
    final active   = children.isNotEmpty ? children[safeIdx] as Map<String, dynamic>? : null;
    final cid      = active?['id'] as String?;

    _fadeCtrl.value = 0;
    if (mounted) setState(() => _loadingDashboard = true);

    try {
      final devices = await _monitoringService.fetchDevices(pid);
      _device = devices.isEmpty ? null : devices.first;

      if (_device != null) {
        final results = await Future.wait<dynamic>([
          _monitoringService.fetchTodaySummary(_device!.deviceId),
          cid != null ? _storyService.getLatestSession(cid) : Future.value(null),
        ]);
        _summary       = results[0] as TodaySummaryPayload?;
        _latestSession = results[1] as Map<String, dynamic>?;
      }
    } catch (e) {
      debugPrint('HomeScreen._bootstrapDashboard: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loadingDashboard = false;
          _counterTarget = _summary?.todayScreenTime ?? 0;
        });
        _fadeCtrl.forward(from: 0);
        _counterCtrl.forward(from: 0);
      }
    }
  }

  // ── device link ────────────────────────────────────────────────────────────

  bool get _hasLinkedDevice {
    final ch = _profile['children'];
    if (ch == null) return false;
    return ch is List && ch.isNotEmpty;
  }

  void _onDeviceLinked() {
    _transitionController.forward().then((_) {
      if (mounted) {
        setState(() => _showDashboard = true);
        _transitionController.reverse();
      }
    });
  }

  // ── actions ────────────────────────────────────────────────────────────────

  Future<void> _handleLockNow() async {
    final dev = _device;
    if (dev == null || _locking) return;

    final children = _profile['children'] as List<dynamic>? ?? [];
    final idx = widget.activeChildIndex.clamp(0, children.isEmpty ? 0 : children.length - 1);
    final name = children.isNotEmpty
        ? ((children[idx] as Map<String, dynamic>)['name'] as String? ?? 'your child')
        : 'your child';

    final confirmed = await ConfirmSheet.show(
      context,
      icon: Icons.lock_rounded,
      iconColor: const Color(0xFFE53E3E),
      title: 'Lock device now?',
      description: "This sends an immediate lock command to $name's device. They won't be able to use any apps.",
      confirmLabel: 'Lock Now',
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;

    HapticFeedback.mediumImpact();
    setState(() => _locking = true);
    final ok = await _monitoringService.lockDevice(dev.deviceId);
    if (!mounted) return;
    setState(() => _locking = false);

    if (ok) {
      AppToast.success(context, "Lock command sent to $name's device");
    } else {
      AppToast.error(context, 'Could not send lock command. Try again.');
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await ConfirmSheet.show(
      context,
      icon: Icons.logout_rounded,
      iconColor: AppColors.softRed,
      title: 'Log out?',
      description: "You'll need to sign in again to access your dashboard.",
      confirmLabel: 'Log out',
      isDestructive: true,
    );
    if (confirm && mounted) {
      setState(() => _isLoading = true);
      await _authService.logout();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _refreshProfile() async {
    final fresh = await _authService.fetchParentProfile();
    if (fresh == null || !mounted) return;
    setState(() {
      _profile = Map<String, dynamic>.from(fresh);
      final rawChildren = fresh['children'];
      _profile['children'] = rawChildren is List ? List<dynamic>.from(rawChildren) : <dynamic>[];
      _showDashboard = _hasLinkedDevice;
    });
    widget.onProfileChanged?.call(_profile);
    if (_hasLinkedDevice && mounted) await _bootstrapDashboard();
  }

  Future<void> _handleAddDevice() async {
    final result = await Navigator.push<ChildProfile>(
      context,
      MaterialPageRoute(builder: (_) => const AddChildProfileScreen()),
    );
    if (result == null || !mounted) return;
    final wasEmpty = !_hasLinkedDevice;
    setState(() {
      (_profile['children'] as List<dynamic>).add(result.toJson());
    });
    final newIdx = (_profile['children'] as List<dynamic>).length - 1;
    widget.onChildChanged(newIdx);
    if (wasEmpty) _onDeviceLinked();
    if (mounted) await _refreshProfile();
  }

  Future<void> _onChildTap(Map<String, dynamic> child) async {
    final status = (child['status'] as String?) ?? 'pending_link';
    switch (status) {
      case 'active':
        final children = _profile['children'] as List<dynamic>;
        final idx = children.indexOf(child);
        if (idx != -1 && mounted) {
          HapticFeedback.selectionClick();
          widget.onChildChanged(idx);
        }
      case 'pending_link':
        final profile = ChildProfile.fromJson(child);
        await Navigator.push(context, MaterialPageRoute(builder: (_) => LinkDeviceScreen(child: profile)));
        if (mounted) await _refreshProfile();
      case 'disabled':
        ConfirmSheet.show(
          context,
          icon: Icons.person_off_rounded,
          iconColor: const Color(0xFFB0AECA),
          title: 'Profile Disabled',
          description: 'This child profile is currently disabled.',
          confirmLabel: 'OK',
          cancelLabel: null,
        );
    }
  }

  void _showDeviceManagementSheet() {
    final children = _profile['children'];
    final List<dynamic> devices = (children is List) ? children : [];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: _DeviceManagementSheet(
          hasDevices: devices.isNotEmpty,
          devices: devices,
          activeChildIndex: widget.activeChildIndex,
          isLoading: _isLoading,
          onChildTap: (child) { Navigator.pop(context); _onChildTap(child); },
          onAddDevice: () { Navigator.pop(context); _handleAddDevice(); },
          onLogout: () { Navigator.pop(context); _handleLogout(); },
        ),
      ),
    );
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5FA),
      body: AnimatedBuilder(
        animation: _transitionFade,
        builder: (context, _) => Opacity(
          opacity: 1.0 - (_transitionFade.value * 0.3),
          child: Transform.scale(
            scale: 1.0 - (_transitionFade.value * 0.02),
            child: _showDashboard ? _buildNormalDashboard() : _buildSetupState(),
          ),
        ),
      ),
      floatingActionButton: _showDashboard && _device != null && !_loadingDashboard
          ? FloatingActionButton.extended(
              onPressed: _locking ? null : _handleLockNow,
              backgroundColor: const Color(0xFFE53E3E),
              elevation: 4,
              icon: _locking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Icon(Icons.lock_rounded, color: Colors.white, size: 20),
              label: const Text(
                'Lock Now',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  letterSpacing: 0.1,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildSetupState() => SetupStateHome(
        parentProfile: _profile,
        onAddDevice: _handleAddDevice,
        onDeviceSwitcherTap: _showDeviceManagementSheet,
      );

  // ── normal dashboard ───────────────────────────────────────────────────────

  Widget _buildNormalDashboard() {
    final children   = _profile['children'] as List<dynamic>? ?? [];
    final safeIndex  = widget.activeChildIndex.clamp(0, children.isEmpty ? 0 : children.length - 1);
    final active     = children.isNotEmpty ? children[safeIndex] as Map<String, dynamic> : null;
    final childName  = active?['name']     as String? ?? '';
    final childAvatar= active?['avatarId'] as String? ?? '';
    final pid        = _profile['id']      as String?;
    final cid        = active?['id']       as String?;

    return SafeArea(
      child: Column(
        children: [
          // Fixed top bar
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 16, 0),
            child: _buildDashboardTopBar(childName: childName, avatarId: childAvatar),
          ),
          const SizedBox(height: 14),
          // Scrollable content
          Expanded(
            child: RefreshIndicator(
              color: _kPurple,
              onRefresh: _bootstrapDashboard,
              child: _loadingDashboard
                  ? const HomeSkeleton()
                  : FadeTransition(
                      opacity: _fadeAnim,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                        child: _buildDashboardContent(
                          childName: childName,
                          pid: pid,
                          cid: cid,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTopBar({required String childName, required String avatarId}) {
    const avatarBg = <String, Color>{
      'bear':    Color(0xFFF7F1E6),
      'cat':     Color(0xFFEAEDF5),
      'chicken': Color(0xFFFFFAE8),
      'gorilla': Color(0xFFEBF0EE),
      'meerkat': Color(0xFFFFF0E6),
      'panda':   Color(0xFFF2F2F2),
      'rabbit':  Color(0xFFE8F8F3),
    };
    final bgColor = avatarBg[avatarId] ?? const Color(0xFFECEAF5);

    return Row(
      children: [
        // Child selector
        GestureDetector(
          onTap: _showDeviceManagementSheet,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
                clipBehavior: Clip.antiAlias,
                child: avatarId.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.asset('assets/avatars/$avatarId.png', fit: BoxFit.contain),
                      )
                    : const Icon(Icons.person_rounded, size: 22, color: Color(0xFF8A8AA3)),
              ),
              const SizedBox(width: 10),
              Text(
                childName.isNotEmpty ? childName : 'My child',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: _kDarkTitle,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: _kMuted),
            ],
          ),
        ),
        const Spacer(),
        // Refresh button
        GestureDetector(
          onTap: _loadingDashboard ? null : _bootstrapDashboard,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Color(0x0C000000), blurRadius: 8, offset: Offset(0, 2))],
            ),
            child: Icon(
              Icons.refresh_rounded,
              size: 19,
              color: _loadingDashboard ? _kMuted : _kPurple,
            ),
          ),
        ),
      ],
    );
  }

  // ── dashboard content ──────────────────────────────────────────────────────

  Widget _buildDashboardContent({required String childName, String? pid, String? cid}) {
    final hasWeekly  = _summary != null && _summary!.weeklyData.isNotEmpty;
    final hasInsight = _summary != null && _summary!.insights.isNotEmpty;
    final hasTopApps = _summary != null && _summary!.topApps.isNotEmpty;
    final hasCats    = _summary != null && _summary!.categoryBreakdown.isNotEmpty;
    final hasBlocked = _summary != null && _summary!.recentBlockedAttempts.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeroCard(pid: pid, childName: childName),
        const SizedBox(height: 14),
        if (hasWeekly) ...[_buildWeeklySparkline(), const SizedBox(height: 14)],
        _buildQuickStats(pid: pid, childName: childName),
        const SizedBox(height: 14),
        // Family Bond snapshot — level + best streak from gamification.
        // Tap into the Bond tab for full interactions (vault, kudos, quests).
        if (cid != null && cid.isNotEmpty) ...[
          BondSnapshotCard(pairingId: cid),
          const SizedBox(height: 14),
        ],
        if (hasInsight) ...[_buildInsightCard(), const SizedBox(height: 14)],
        _buildStoryCard(pid: pid, cid: cid),
        const SizedBox(height: 14),
        if (hasTopApps) ...[_buildTopAppsCard(pid: pid, childName: childName), const SizedBox(height: 14)],
        if (hasCats) ...[_buildCategoryCard(), const SizedBox(height: 14)],
        if (hasBlocked) _buildBlockedAttemptsCard(pid: pid, childName: childName),
      ],
    );
  }

  // ── section: hero card ─────────────────────────────────────────────────────

  Widget _buildHeroCard({String? pid, required String childName}) {
    final hasDevice  = _device != null;
    final todayMs    = _summary?.todayScreenTime ?? 0;
    final yestMs     = _summary?.yesterdayScreenTime ?? 0;
    final avgMs      = _summary?.weeklyAverage ?? 0;
    final label      = _summary?.usageLabel ?? 'None';
    final syncTs     = _summary?.lastUploadAt;
    final isOnline   = _device?.isOnline ?? false;
    final deltaMs    = todayMs - yestMs;
    final deltaUp    = deltaMs > 0;

    return GestureDetector(
      onTap: pid != null
          ? () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DeviceUsageScreen(parentId: pid, childName: childName),
              ))
          : null,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _kPurple.withOpacity(0.35),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: !hasDevice
            ? _buildHeroNoDevice()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "TODAY'S USAGE",
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withOpacity(0.65),
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedBuilder(
                              animation: _counterCtrl,
                              builder: (_, __) {
                                final animated = IntTween(begin: 0, end: _counterTarget)
                                    .animate(CurvedAnimation(
                                        parent: _counterCtrl,
                                        curve: Curves.easeOut))
                                    .value;
                                return Text(
                                  animated == 0 ? '—' : _fmtMin(animated),
                                  style: const TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    height: 1.0,
                                    letterSpacing: -1.5,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      // Usage label badge
                      if (label != 'None')
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: _usageLabelColor(label).withOpacity(0.22),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _usageLabelColor(label).withOpacity(0.55)),
                          ),
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (yestMs > 0 || todayMs > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          deltaUp ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          size: 14,
                          color: deltaUp ? const Color(0xFFFC8181) : const Color(0xFF68D391),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          deltaMs == 0
                              ? 'Same as yesterday'
                              : '${_fmtMin(deltaMs.abs())} ${deltaUp ? 'more' : 'less'} than yesterday',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: deltaMs == 0
                                ? Colors.white.withOpacity(0.55)
                                : deltaUp
                                    ? const Color(0xFFFC8181)
                                    : const Color(0xFF68D391),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(height: 1, color: Colors.white.withOpacity(0.13)),
                  const SizedBox(height: 12),
                  // Bottom info row
                  Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isOnline)
                              AnimatedBuilder(
                                animation: _pulseCtrl,
                                builder: (_, __) => Transform.scale(
                                  scale: 1.0 + _pulseCtrl.value * 1.4,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF68D391).withAlpha(
                                          (180 * (1.0 - _pulseCtrl.value)).round()),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isOnline
                                    ? const Color(0xFF68D391)
                                    : const Color(0xFFFC8181),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isOnline ? 'Online' : 'Offline',
                        style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.85), fontWeight: FontWeight.w500),
                      ),
                      Text(
                        '  ·  ${_fmtSyncTime(syncTs)}',
                        style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.55)),
                      ),
                      if (avgMs > 0)
                        Text(
                          '  ·  ~${_fmtMin(avgMs)}/day',
                          style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.55)),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeroNoDevice() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.devices_outlined, color: Colors.white70, size: 32),
        const SizedBox(height: 12),
        const Text('No device paired yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
        const SizedBox(height: 4),
        Text('Add a child device to see usage data',
            style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.7))),
      ],
    );
  }

  // ── section: weekly sparkline ─────────────────────────────────────────────

  Widget _buildWeeklySparkline() {
    final days    = _summary!.weeklyData;
    final maxTime = days.map((d) => d.screenTime).fold(0, max);

    return _wrapCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('This Week', icon: Icons.bar_chart_rounded),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: days.map((day) {
                final pct = maxTime > 0 ? (day.screenTime / maxTime).clamp(0.0, 1.0) : 0.0;
                final barH = 4.0 + pct * 52.0;
                return _buildSparkBar(day, barH);
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSparkBar(WeeklyDay day, double barH) {
    final isToday = day.isToday;
    final lbl = day.dayLabel.length >= 3 ? day.dayLabel.substring(0, 3) : day.dayLabel;
    return SizedBox(
      width: 34,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isToday && day.screenTime > 0)
            Text(
              _fmtMin(day.screenTime),
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _kPurple),
              textAlign: TextAlign.center,
            )
          else
            const SizedBox(height: 13),
          const SizedBox(height: 3),
          Container(
            width: 24,
            height: barH,
            decoration: BoxDecoration(
              color: isToday ? _kPurple : _kPurpleFaint,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            lbl,
            style: TextStyle(
              fontSize: 10,
              color: isToday ? _kPurple : _kMuted,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          if (isToday)
            Container(
              margin: const EdgeInsets.only(top: 3),
              width: 4, height: 4,
              decoration: const BoxDecoration(color: _kPurple, shape: BoxShape.circle),
            )
          else
            const SizedBox(height: 7),
        ],
      ),
    );
  }

  // ── section: quick stats ───────────────────────────────────────────────────

  Widget _buildQuickStats({String? pid, required String childName}) {
    final blocked   = _summary?.totalBlockedToday ?? 0;
    final peakLabel = _summary?.peakHourLabel ?? '—';

    String topCat    = '—';
    Color  catColor  = _kMuted;
    if (_summary != null && _summary!.categoryBreakdown.isNotEmpty) {
      final top = _summary!.categoryBreakdown.first;
      topCat   = top.category;
      catColor = _categoryColor(topCat);
    }

    return Row(
      children: [
        Expanded(
          child: _statChip(
            icon: Icons.block_rounded,
            iconColor: const Color(0xFFE53E3E),
            iconBg: const Color(0xFFFFF5F5),
            value: '$blocked',
            label: 'Blocked today',
            onTap: pid != null
                ? () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => AppUsageScreen(parentId: pid, childName: childName),
                    ))
                : null,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statChip(
            icon: Icons.schedule_rounded,
            iconColor: const Color(0xFFD69E2E),
            iconBg: const Color(0xFFFFFBEB),
            value: peakLabel.isNotEmpty ? peakLabel : '—',
            label: 'Peak hour',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statChip(
            icon: Icons.category_rounded,
            iconColor: catColor,
            iconBg: catColor.withOpacity(0.1),
            value: topCat,
            label: 'Top category',
          ),
        ),
      ],
    );
  }

  Widget _statChip({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
    VoidCallback? onTap,
  }) {
    return _wrapCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34, height: 34,
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kDarkTitle, height: 1.0),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 10, color: _kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  // ── section: AI insight ────────────────────────────────────────────────────

  Widget _buildInsightCard() {
    final sorted = [..._summary!.insights]
      ..sort((a, b) {
        const order = {'high': 0, 'medium': 1, 'low': 2};
        return (order[a.severity] ?? 3).compareTo(order[b.severity] ?? 3);
      });
    final top   = sorted.first;
    final color = _severityColor(top.severity);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: color),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                child: Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(_insightIcon(top.icon), color: color, size: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        top.severity == 'high' ? 'Alert' : top.severity == 'medium' ? 'Heads up' : 'Insight',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        top.text,
                        style: const TextStyle(fontSize: 13, color: _kDarkTitle, height: 1.4),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── section: story card ────────────────────────────────────────────────────

  Widget _buildStoryCard({String? pid, String? cid}) {
    final session = _latestSession;
    final status  = session?['status']         as String?;
    final world   = session?['story_world']    as String?;
    final tone    = session?['narrative_tone'] as String?;
    final chars   = (session?['selected_characters'] as List<dynamic>?)
            ?.cast<String>() ??
        [];
    final mood = session?['story_mood'] as String?;

    return GestureDetector(
      onTap: (pid != null && cid != null)
          ? () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      DailyConfigScreen(parentId: pid, childId: cid),
                ),
              );
            }
          : null,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF160840), Color(0xFF3B1E8E), Color(0xFF1A0A50)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2D1B69).withAlpha(100),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Decorative star cluster top-right
            Positioned(
              top: 14, right: 20,
              child: Icon(Icons.auto_awesome_rounded,
                  color: Colors.white.withAlpha(55), size: 20),
            ),
            Positioned(
              top: 38, right: 52,
              child: _starDot(3.5, Colors.white.withAlpha(70)),
            ),
            Positioned(
              top: 14, right: 56,
              child: _starDot(2.5, Colors.white.withAlpha(50)),
            ),
            Positioned(
              top: 54, right: 28,
              child: _starDot(2, Colors.white.withAlpha(40)),
            ),
            Positioned(
              top: 10, right: 90,
              child: _starDot(2, Colors.white.withAlpha(35)),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row
                  Row(
                    children: [
                      Icon(Icons.auto_stories_rounded,
                          color: Colors.white.withAlpha(190), size: 16),
                      const SizedBox(width: 7),
                      Text(
                        'Story of the Day',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withAlpha(190),
                          letterSpacing: 0.4,
                        ),
                      ),
                      const Spacer(),
                      if (session != null) _storyStatusBadge(status),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (session == null)
                    _storyEmptyState()
                  else
                    _storyDetails(status, world, tone, chars, mood),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _starDot(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _storyStatusBadge(String? status) {
    final color = switch (status) {
      'completed'  => const Color(0xFF68D391),
      'generating' => const Color(0xFFF6AD55),
      'ready'      => const Color(0xFF68D391),
      'error'      => const Color(0xFFFC8181),
      _            => Colors.white60,
    };
    final label = switch (status) {
      'completed'  => 'Done',
      'generating' => 'Generating',
      'ready'      => 'Ready',
      'error'      => 'Error',
      _            => 'Draft',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Widget _storyEmptyState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "No story yet tonight",
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          "Set up an AI-powered story for your child",
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withAlpha(160),
          ),
        ),
        const SizedBox(height: 18),
        // Breathing CTA button using pulseCtrl
        AnimatedBuilder(
          animation: _pulseCtrl,
          builder: (_, __) => Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white
                  .withAlpha((185 + (_pulseCtrl.value * 28)).round()),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withAlpha(
                      (28 + (_pulseCtrl.value * 22)).round()),
                  blurRadius: 10 + (_pulseCtrl.value * 8),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Start tonight's story",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D1B69),
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded,
                    size: 14, color: Color(0xFF2D1B69)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _storyDetails(
      String? status, String? world, String? tone, List<String> chars, String? mood) {
    final actionLabel = switch (status) {
      'completed'  => 'Read story',
      'generating' => 'Generating…',
      'ready'      => 'Read story',
      _            => 'Continue',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (world != null)
          Text(
            world,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
              height: 1.1,
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (tone != null) _darkPill(tone),
            if (mood != null) _darkPill(mood),
          ],
        ),
        if (chars.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'With: ${chars.take(3).join(', ')}${chars.length > 3 ? ' +${chars.length - 3}' : ''}',
            style: TextStyle(
                fontSize: 12, color: Colors.white.withAlpha(155)),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(22),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withAlpha(45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withAlpha(210),
                ),
              ),
              if (status != 'generating') ...[
                const SizedBox(width: 5),
                Icon(Icons.arrow_forward_rounded,
                    size: 14, color: Colors.white.withAlpha(210)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _darkPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withAlpha(40)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white.withAlpha(200),
        ),
      ),
    );
  }

  // ── section: top apps ──────────────────────────────────────────────────────

  Widget _buildTopAppsCard({String? pid, required String childName}) {
    final apps    = _summary!.topApps.take(3).toList();
    final maxTime = apps.isNotEmpty ? apps.first.time : 1;

    return _wrapCard(
      onTap: pid != null
          ? () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => AppUsageScreen(parentId: pid, childName: childName),
              ))
          : null,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'Top Apps Today',
              icon: Icons.apps_rounded,
              onSeeAll: pid != null
                  ? () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => AppUsageScreen(parentId: pid, childName: childName),
                      ))
                  : null,
            ),
            const SizedBox(height: 14),
            ...apps.asMap().entries.map((e) => Column(
                  children: [
                    if (e.key > 0) Divider(height: 20, thickness: 1, color: _kBorder),
                    _appRow(e.value, maxTime),
                  ],
                )),
          ],
        ),
      ),
    );
  }

  Widget _appRow(AppStat app, int maxTime) {
    final pct = maxTime > 0 ? (app.time / maxTime).clamp(0.0, 1.0) : 0.0;
    return Row(
      children: [
        AppIconView(iconBase64: app.icon, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(app.name,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _kDarkTitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  Text(_fmtMin(app.time),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _kPurple)),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  backgroundColor: _kPurpleFaint,
                  valueColor: const AlwaysStoppedAnimation(_kPurple),
                  minHeight: 5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── section: category breakdown ────────────────────────────────────────────

  Widget _buildCategoryCard() {
    final cats = _summary!.categoryBreakdown.take(4).toList();
    final maxPct = cats.isNotEmpty ? cats.first.percent : 1.0;

    return _wrapCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('Usage by Category', icon: Icons.donut_small_rounded),
            const SizedBox(height: 14),
            ...cats.asMap().entries.map((e) => Column(
                  children: [
                    if (e.key > 0) const SizedBox(height: 10),
                    _categoryRow(e.value, maxPct),
                  ],
                )),
          ],
        ),
      ),
    );
  }

  Widget _categoryRow(CategoryBreakdown cat, double maxPct) {
    final color = _categoryColor(cat.category);
    final pct   = maxPct > 0 ? (cat.percent / maxPct).clamp(0.0, 1.0) : 0.0;

    return Row(
      children: [
        Container(
          width: 8, height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 88,
          child: Text(cat.category,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _kDarkTitle),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: color.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text(
            '${cat.percent.round()}%',
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ],
    );
  }

  // ── section: blocked attempts ──────────────────────────────────────────────

  Widget _buildBlockedAttemptsCard({String? pid, required String childName}) {
    final attempts     = _summary!.recentBlockedAttempts.take(3).toList();
    final totalBlocked = _summary!.totalBlockedToday;

    return _wrapCard(
      onTap: pid != null
          ? () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => AppUsageScreen(parentId: pid, childName: childName),
              ))
          : null,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'Blocked Attempts',
              icon: Icons.block_rounded,
              badge: totalBlocked > 0 ? '$totalBlocked' : null,
              onSeeAll: totalBlocked > 3 && pid != null
                  ? () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => AppUsageScreen(parentId: pid, childName: childName),
                      ))
                  : null,
            ),
            const SizedBox(height: 14),
            ...attempts.asMap().entries.map((e) => Column(
                  children: [
                    if (e.key > 0) Divider(height: 18, thickness: 1, color: _kBorder),
                    _attemptRow(e.value),
                  ],
                )),
          ],
        ),
      ),
    );
  }

  Widget _attemptRow(RecentAttempt attempt) {
    final reasonLabel = switch (attempt.reason) {
      'PARENT_BLOCKED'        => 'Parent blocked',
      'DAILY_BUDGET_REACHED'  => 'Budget reached',
      'OUTSIDE_ALLOWED_HOURS' => 'Outside hours',
      _                       => 'Blocked',
    };

    return Row(
      children: [
        AppIconView(iconBase64: attempt.icon, size: 36, muted: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(attempt.appName,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _kDarkTitle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('${attempt.dayHeader} · ${attempt.timeHm}',
                  style: const TextStyle(fontSize: 11, color: _kMuted)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF5F5),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(reasonLabel,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFE53E3E))),
        ),
      ],
    );
  }

  // ── shared UI helpers ──────────────────────────────────────────────────────

  Widget _sectionHeader(String label, {IconData? icon, VoidCallback? onSeeAll, String? badge}) {
    return Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 15, color: _kPurple), const SizedBox(width: 6)],
        Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _kDarkTitle, letterSpacing: 0.1)),
        if (badge != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFE53E3E).withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(badge,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFE53E3E))),
          ),
        ],
        if (onSeeAll != null) ...[
          const Spacer(),
          GestureDetector(
            onTap: onSeeAll,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('See all', style: TextStyle(fontSize: 12, color: _kPurple, fontWeight: FontWeight.w600)),
                Icon(Icons.chevron_right_rounded, size: 16, color: _kPurple),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _wrapCard({required Widget child, VoidCallback? onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x09000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: _kPurple.withOpacity(0.04),
            highlightColor: _kPurple.withOpacity(0.02),
            child: child,
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Device Management Bottom Sheet
// ══════════════════════════════════════════════════════════════════════════════

class _DeviceManagementSheet extends StatelessWidget {
  final bool hasDevices;
  final List<dynamic> devices;
  final int activeChildIndex;
  final bool isLoading;
  final void Function(Map<String, dynamic>) onChildTap;
  final VoidCallback onAddDevice;
  final VoidCallback onLogout;

  const _DeviceManagementSheet({
    required this.hasDevices,
    required this.devices,
    required this.activeChildIndex,
    required this.isLoading,
    required this.onChildTap,
    required this.onAddDevice,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF6F5FA),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 24),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Manage Devices',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF2D1B69))),
              ),
              const SizedBox(height: 24),
              if (!hasDevices) ...[
                Container(
                  width: 68, height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7A5AF8).withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.devices_outlined, size: 34, color: Color(0xFF7A5AF8)),
                ),
                const SizedBox(height: 16),
                const Text('No child devices added yet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF2D1B69))),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "Add your child's device to start monitoring their screen time and activity",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.4, color: Colors.grey[600]),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : onAddDevice,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7A5AF8),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    child: const Text('Add Child Device',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
                  ),
                ),
              ] else ...[
                ...devices.asMap().entries.map((entry) {
                  final i      = entry.key;
                  final device = entry.value;
                  if (device is! Map<String, dynamic>) return const SizedBox.shrink();
                  return _deviceListItem(device: device, isActive: i == activeChildIndex, onTap: () => onChildTap(device));
                }),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: isLoading ? null : onAddDevice,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Add Another Child'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7A5AF8),
                      side: BorderSide(color: const Color(0xFF7A5AF8).withOpacity(0.3), width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Divider(height: 1, color: Colors.grey[300]),
              const SizedBox(height: 24),
              Opacity(
                opacity: 0.65,
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: TextButton.icon(
                    onPressed: isLoading ? null : onLogout,
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Logout', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFDC4444),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final (label, color) = switch (status) {
      'active'       => ('Active', Colors.green),
      'disabled'     => ('Disabled', Colors.red),
      _              => ('Pending Link', Colors.orange),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Widget _deviceListItem({
    required Map<String, dynamic> device,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final name     = (device['name']     as String?) ?? 'Device';
    final avatarId = (device['avatarId'] as String?) ?? '';
    final status   = (device['status']   as String?) ?? 'pending_link';

    const avatarBg = <String, Color>{
      'bear':    Color(0xFFF7F1E6),
      'cat':     Color(0xFFEAEDF5),
      'chicken': Color(0xFFFFFAE8),
      'gorilla': Color(0xFFEBF0EE),
      'meerkat': Color(0xFFFFF0E6),
      'panda':   Color(0xFFF2F2F2),
      'rabbit':  Color(0xFFE8F8F3),
    };
    final bgColor         = avatarBg[avatarId] ?? const Color(0xFFECEAF5);
    final isActiveLinked  = isActive && status == 'active';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isActiveLinked ? const Color(0xFF7A5AF8).withOpacity(0.06) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActiveLinked ? const Color(0xFF7A5AF8).withOpacity(0.35) : const Color(0xFFE8E6F0),
              width: isActiveLinked ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
                clipBehavior: Clip.antiAlias,
                child: avatarId.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.asset('assets/avatars/$avatarId.png', fit: BoxFit.contain),
                      )
                    : const Icon(Icons.person_rounded, size: 20, color: Color(0xFF8A8AA3)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isActiveLinked ? FontWeight.w700 : FontWeight.w600,
                          color: const Color(0xFF2D1B69),
                        )),
                    const SizedBox(height: 4),
                    _statusBadge(status),
                    if (status == 'pending_link') ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: onTap,
                        child: const Text('Link Device',
                            style: TextStyle(fontSize: 12, color: Colors.orange, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isActiveLinked)
                const Icon(Icons.check_circle_rounded, size: 20, color: Color(0xFF7A5AF8)),
            ],
          ),
        ),
      ),
    );
  }
}
