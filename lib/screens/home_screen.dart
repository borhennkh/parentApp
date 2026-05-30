import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/auth_service.dart';
import '../models/child_profile.dart';
import 'login_screen.dart';
import 'home/setup_state_home.dart';
import 'child_profile/add_child_profile_screen.dart';
import 'child_profile/link_device_screen.dart';
import 'monitoring/app_usage_screen.dart';
import 'monitoring/device_usage_screen.dart';
import 'daily_config_screen.dart';
import '../features/bonding/screens/bond_dashboard_screen.dart';
import '../features/psychiatrist/screens/psychiatrist_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> parentProfile;

  const HomeScreen({
    super.key,
    required this.parentProfile,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  bool _isLoading = false;

  // Mutable local copy of the parent profile so children updates are reflected
  late Map<String, dynamic> _profile;

  // Index of the currently active/displayed child
  int _activeChildIndex = 0;

  static const _kActiveChildKey = 'active_child_id';

  // ── Transition animation ──
  late final AnimationController _transitionController;
  late final Animation<double> _transitionFade;
  bool _showDashboard = false;

  @override
  void initState() {
    super.initState();
    // Deep-copy the profile so mutations don't affect the original widget param
    _profile = Map<String, dynamic>.from(widget.parentProfile);
    final rawChildren = widget.parentProfile['children'];
    _profile['children'] = rawChildren is List ? List<dynamic>.from(rawChildren) : <dynamic>[];

    // Restore last-used child from persistent storage
    _restoreActiveChild();

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _transitionFade = CurvedAnimation(
      parent: _transitionController,
      curve: Curves.easeInOut,
    );
    _showDashboard = _hasLinkedDevice;
  }

  @override
  void dispose() {
    _transitionController.dispose();
    super.dispose();
  }

  // ── Persistence helpers ──

  Future<void> _restoreActiveChild() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString(_kActiveChildKey);
    final children = _profile['children'] as List<dynamic>? ?? [];

    if (!mounted) return;

    // 1. Try to restore the previously selected child (any status)
    if (savedId != null) {
      final idx = children.indexWhere(
        (c) => c is Map && c['id'] == savedId,
      );
      if (idx != -1 && mounted) {
        setState(() => _activeChildIndex = idx);
        return;
      }
    }

    // 2. Prefer the first active child
    final firstActiveIdx = children.indexWhere(
      (c) => c is Map && c['status'] == 'active',
    );
    if (firstActiveIdx != -1 && mounted) {
      setState(() => _activeChildIndex = firstActiveIdx);
      return;
    }

    // 3. Fall back to index 0 (pending_link or disabled) so a child is always shown
    if (children.isNotEmpty && mounted) {
      setState(() => _activeChildIndex = 0);
    }
  }

  Future<void> _persistActiveChild(int index) async {
    final children = _profile['children'] as List<dynamic>? ?? [];
    if (index < 0 || index >= children.length) return;
    final child = children[index];
    final id = child is Map ? child['id'] as String? : null;
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveChildKey, id);
  }

  // ── Device link state ──
  // Returns true when ANY child exists (pending_link, active, or disabled).
  // The parent must be able to see and manage children regardless of status.
  // Status only controls what happens when a child row is tapped.
  bool get _hasLinkedDevice {
    final children = _profile['children'];
    if (children == null) return false;
    if (children is List) return children.isNotEmpty;
    return false;
  }

  /// Premium animated transition from setup → dashboard.
  void _onDeviceLinked() {
    _transitionController.forward().then((_) {
      if (mounted) {
        setState(() => _showDashboard = true);
        _transitionController.reverse();
      }
    });
  }

  // ── Actions ──

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.softRed,
            ),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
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
      _profile['children'] = rawChildren is List
          ? List<dynamic>.from(rawChildren)
          : <dynamic>[];
      _showDashboard = _hasLinkedDevice;
    });
    await _restoreActiveChild();
  }

  void _handleAddDevice() async {
    final result = await Navigator.push<ChildProfile>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddChildProfileScreen(),
      ),
    );

    if (result == null || !mounted) return;

    // If this is the first child ever (any status), trigger the animated
    // setup → dashboard transition so the parent sees their child list.
    final wasEmpty = !_hasLinkedDevice;
    setState(() {
      (_profile['children'] as List<dynamic>).add(result.toJson());
      // Point the view at the newly added child
      _activeChildIndex = (_profile['children'] as List<dynamic>).length - 1;
    });
    if (wasEmpty) _onDeviceLinked();
    if (mounted) await _refreshProfile();
  }

  // ── Status-aware child tap routing ──

  Future<void> _onChildTap(Map<String, dynamic> child) async {
    final String status = (child['status'] as String?) ?? 'pending_link';
    switch (status) {
      case 'active':
        final children = _profile['children'] as List<dynamic>;
        final idx = children.indexOf(child);
        if (idx != -1 && mounted) {
          setState(() => _activeChildIndex = idx);
          _persistActiveChild(idx);
        }

      case 'pending_link':
        // Navigate to LinkDeviceScreen; refresh profile on return
        final profile = ChildProfile.fromJson(child);
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LinkDeviceScreen(child: profile)),
        );
        if (mounted) await _refreshProfile();

      case 'disabled':
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Child Disabled'),
            content: const Text('This child profile is currently disabled.'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
    }
  }

  // ── Device management bottom sheet ──

  void _showDeviceManagementSheet() {
    final children = _profile['children'];
    final List<dynamic> devices = (children is List) ? children : [];
    final hasDevices = devices.isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: _DeviceManagementSheet(
            hasDevices: hasDevices,
            devices: devices,
            activeChildIndex: _activeChildIndex,
            isLoading: _isLoading,
            onChildTap: (child) {
              Navigator.pop(context);
              _onChildTap(child);
            },
            onAddDevice: () {
              Navigator.pop(context);
              _handleAddDevice();
            },
            onLogout: () {
              Navigator.pop(context);
              _handleLogout();
            },
          ),
        );
      },
    );
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5FA),
      body: AnimatedBuilder(
        animation: _transitionFade,
        builder: (context, child) {
          return Opacity(
            opacity: 1.0 - (_transitionFade.value * 0.3),
            child: Transform.scale(
              scale: 1.0 - (_transitionFade.value * 0.02),
              child: _showDashboard
                  ? _buildNormalDashboard()
                  : _buildSetupState(),
            ),
          );
        },
      ),
    );
  }

  /// Setup state – no child device connected yet.
  Widget _buildSetupState() {
    return SetupStateHome(
      parentProfile: _profile,
      onAddDevice: _handleAddDevice,
      onDeviceSwitcherTap: _showDeviceManagementSheet,
    );
  }

  /// Normal dashboard – rendered when a child device IS linked.
  Widget _buildNormalDashboard() {
    final children = (_profile['children'] as List<dynamic>? ?? []);
    // Clamp in case a child was removed
    final safeIndex = _activeChildIndex.clamp(0, children.isEmpty ? 0 : children.length - 1);
    final active = children.isNotEmpty ? children[safeIndex] as Map<String, dynamic> : null;
    final childName   = active?['name']     as String? ?? '';
    final childAvatar = active?['avatarId'] as String? ?? '';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            // ── Top bar with active child ──
            _buildDashboardTopBar(
              childName: childName,
              avatarId: childAvatar,
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: _MonitoringDashCard(
                    icon: Icons.insights_rounded,
                    title: 'Device usage',
                    subtitle: 'Understand behavior',
                    onTap: () {
                      final pid = _profile['id'] as String?;
                      if (pid == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DeviceUsageScreen(
                            parentId: pid,
                            childName: childName,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MonitoringDashCard(
                    icon: Icons.apps_rounded,
                    title: 'App usage',
                    subtitle: 'Allow or block apps',
                    onTap: () {
                      final pid = _profile['id'] as String?;
                      if (pid == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => AppUsageScreen(
                            parentId: pid,
                            childName: childName,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MonitoringDashCard(
                    icon: Icons.auto_stories_rounded,
                    title: 'Story AI',
                    subtitle: 'Daily configuration',
                    onTap: () {
                      final pid = _profile['id'] as String?;
                      final cid = active?['id'] as String?;
                      if (pid == null || cid == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DailyConfigScreen(
                            parentId: pid,
                            childId: cid,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MonitoringDashCard(
                    icon: Icons.favorite_rounded,
                    title: 'Family Bond',
                    subtitle: 'Kudos, streaks & vault',
                    onTap: () {
                      final pid = _profile['id'] as String?;
                      final cid = active?['id'] as String?;
                      // pairingId stored as 'pairing_id' in the child map
                      final pairingId =
                          (active?['pairing_id'] as String?) ??
                          (active?['id'] as String? ?? '');
                      if (pid == null || cid == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => BondDashboardScreen(
                            pairingId: pairingId,
                            parentId: pid,
                            childId: cid,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MonitoringDashCard(
                    icon: Icons.psychology_rounded,
                    title: 'Family Wellbeing',
                    subtitle: 'Mood, trends & support',
                    onTap: () {
                      final pid = _profile['id'] as String?;
                      final cid = active?['id'] as String?;
                      if (pid == null || cid == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PsychiatristScreen(
                            parentId: pid,
                            childId: cid,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Requires monitoring-service on port 8001 (see DJANGO_BASE_URL).',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }

  /// Top bar shown when a child IS linked.
  /// Shows only the child's avatar + name (large) — tappable to open device sheet.
  Widget _buildDashboardTopBar({
    required String childName,
    required String avatarId,
  }) {
    const _avatarBg = <String, Color>{
      'bear':    Color(0xFFF7F1E6),
      'cat':     Color(0xFFEAEDF5),
      'chicken': Color(0xFFFFFAE8),
      'gorilla': Color(0xFFEBF0EE),
      'meerkat': Color(0xFFFFF0E6),
      'panda':   Color(0xFFF2F2F2),
      'rabbit':  Color(0xFFE8F8F3),
    };
    final bgColor = _avatarBg[avatarId] ?? const Color(0xFFECEAF5);

    return GestureDetector(
      onTap: _showDeviceManagementSheet,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Avatar circle
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            child: avatarId.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(4),
                    child: Image.asset(
                      'assets/avatars/$avatarId.png',
                      fit: BoxFit.contain,
                    ),
                  )
                : const Icon(Icons.person_rounded,
                    size: 22, color: Color(0xFF8A8AA3)),
          ),
          const SizedBox(width: 10),
          // Child name
          Text(
            childName.isNotEmpty ? childName : 'My child',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2D1B69),
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: Color(0xFF9893B4),
          ),
        ],
      ),
    );
  }
}

class _MonitoringDashCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MonitoringDashCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFF7A5AF8), size: 28),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D1B69),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Device Management Bottom Sheet Widget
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
              // Drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Manage Devices',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D1B69),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // STATE A: Empty state OR STATE B: Device list
              if (!hasDevices) ...[
                // Empty state illustration
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7A5AF8).withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.devices_outlined,
                    size: 34,
                    color: Color(0xFF7A5AF8),
                  ),
                ),
                const SizedBox(height: 16),

                // Title
                const Text(
                  'No child devices added yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D1B69),
                  ),
                ),
                const SizedBox(height: 8),

                // Subtitle
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Add your child\'s device to start monitoring their screen time and activity',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Primary CTA button
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : onAddDevice,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7A5AF8),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Add Child Device',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Device list
                ...devices.asMap().entries.map((entry) {
                  final i      = entry.key;
                  final device = entry.value;
                  if (device is! Map<String, dynamic>) return const SizedBox.shrink();
                  return _buildDeviceListItem(
                    device: device,
                    isActive: i == activeChildIndex,
                    onTap: () => onChildTap(device),
                  );
                }),
                const SizedBox(height: 12),

                // Add another device button (secondary style)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: isLoading ? null : onAddDevice,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Add Another Child'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7A5AF8),
                      side: BorderSide(
                        color: const Color(0xFF7A5AF8).withOpacity(0.3),
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Divider + Logout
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
                    label: const Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFDC4444),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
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
    final String label;
    final Color color;
    switch (status) {
      case 'active':
        label = 'Active';
        color = Colors.green;
      case 'disabled':
        label = 'Disabled';
        color = Colors.red;
      case 'pending_link':
      default:
        label = 'Pending Link';
        color = Colors.orange;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDeviceListItem({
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
    final bgColor = avatarBg[avatarId] ?? const Color(0xFFECEAF5);
    final isActiveAndLinked = isActive && status == 'active';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isActiveAndLinked
                ? const Color(0xFF7A5AF8).withOpacity(0.06)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActiveAndLinked
                  ? const Color(0xFF7A5AF8).withOpacity(0.35)
                  : const Color(0xFFE8E6F0),
              width: isActiveAndLinked ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                clipBehavior: Clip.antiAlias,
                child: avatarId.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.asset(
                          'assets/avatars/$avatarId.png',
                          fit: BoxFit.contain,
                        ),
                      )
                    : const Icon(Icons.person_rounded,
                        size: 20, color: Color(0xFF8A8AA3)),
              ),
              const SizedBox(width: 12),
              // Name + status badge + optional CTA
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isActiveAndLinked
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: const Color(0xFF2D1B69),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _statusBadge(status),
                    if (status == 'pending_link') ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: onTap,
                        child: const Text(
                          'Link Device',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ] else if (status == 'disabled') ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Disabled',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Trailing indicator
              if (isActiveAndLinked)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: Color(0xFF7A5AF8),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
