import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import '../features/bonding/data/bonding_api.dart';
import '../features/bonding/screens/bond_dashboard_screen.dart';
import 'home_screen.dart';
import 'monitoring/app_usage_screen.dart';
import 'monitoring/device_usage_screen.dart';
import 'settings/settings_screen.dart';

const _kActiveChildKey = 'active_child_id';
const _kPurple         = Color(0xFF7A5AF8);

// Height of the floating nav bar pill (icon + label)
const _kNavHeight      = 68.0;
// Gap between the pill bottom and the safe-area bottom edge
const _kNavGap         = 14.0;
// Horizontal margin so the pill doesn't span full width
const _kNavHPadding    = 20.0;

class MainShell extends StatefulWidget {
  final Map<String, dynamic> parentProfile;
  const MainShell({super.key, required this.parentProfile});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late Map<String, dynamic> _profile;
  int _activeChildIndex = 0;
  int _currentTab       = 0;

  // Pending-action count on the Bond tab — drives the red dot badge over the
  // heart icon. Sum of REQUESTED time-pass + REQUESTED prize redemptions for
  // the active child.
  final _bondingApi = BondingApi();
  int _bondPendingCount = 0;
  Timer? _bondPoll;

  @override
  void initState() {
    super.initState();
    _profile = _copyProfile(widget.parentProfile);
    _restoreActiveChild();
    // Poll pending Bond actions every 45s while the shell is alive. Cheap:
    // 2 small GETs per tick. Cancelled in dispose.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshBondPending());
    _bondPoll = Timer.periodic(
      const Duration(seconds: 45), (_) => _refreshBondPending(),
    );
  }

  @override
  void dispose() {
    _bondPoll?.cancel();
    super.dispose();
  }

  Future<void> _refreshBondPending() async {
    final pid = _activeChildId;
    if (pid.isEmpty || !mounted) return;
    try {
      final passes = await _bondingApi.timePasses(pid);
      final reds   = await _bondingApi.redemptions(pid);
      final count = passes.where((p) => p['status'] == 'REQUESTED').length
                  + reds.where((r) => r['status'] == 'REQUESTED').length;
      if (mounted) setState(() => _bondPendingCount = count);
    } catch (_) {
      // Network hiccup → ignore; the next poll will retry.
    }
  }

  Map<String, dynamic> _copyProfile(Map<String, dynamic> raw) {
    final p = Map<String, dynamic>.from(raw);
    final rawChildren = raw['children'];
    p['children'] =
        rawChildren is List ? List<dynamic>.from(rawChildren) : <dynamic>[];
    return p;
  }

  Future<void> _restoreActiveChild() async {
    final prefs    = await SharedPreferences.getInstance();
    final savedId  = prefs.getString(_kActiveChildKey);
    final children = _profile['children'] as List<dynamic>? ?? [];
    if (!mounted) return;

    if (savedId != null) {
      final idx = children.indexWhere((c) => c is Map && c['id'] == savedId);
      if (idx != -1) { setState(() => _activeChildIndex = idx); return; }
    }
    final firstActive =
        children.indexWhere((c) => c is Map && c['status'] == 'active');
    if (firstActive != -1) { setState(() => _activeChildIndex = firstActive); return; }
    if (children.isNotEmpty) setState(() => _activeChildIndex = 0);
  }

  Future<void> _persistActiveChild(int index) async {
    final children = _profile['children'] as List<dynamic>? ?? [];
    if (index < 0 || index >= children.length) return;
    final child = children[index];
    final id    = child is Map ? child['id'] as String? : null;
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveChildKey, id);
  }

  void _onChildChanged(int index) {
    setState(() => _activeChildIndex = index);
    _persistActiveChild(index);
    // New active child → refresh the Bond badge for the new pairing.
    _refreshBondPending();
  }

  void _onProfileChanged(Map<String, dynamic> updated) =>
      setState(() => _profile = _copyProfile(updated));

  String get _parentId => _profile['id'] as String? ?? '';

  String get _activeChildName {
    final children = _profile['children'] as List<dynamic>? ?? [];
    if (children.isEmpty) return '';
    final safeIdx = _activeChildIndex.clamp(0, children.length - 1);
    final child   = children[safeIdx];
    return child is Map ? (child['name'] as String? ?? '') : '';
  }

  // Bonding/gamification screens key by the child profile id (which doubles
  // as the gamification pairing_id on the backend).
  String get _activeChildId {
    final children = _profile['children'] as List<dynamic>? ?? [];
    if (children.isEmpty) return '';
    final safeIdx = _activeChildIndex.clamp(0, children.length - 1);
    final child   = children[safeIdx];
    return child is Map ? (child['id'] as String? ?? '') : '';
  }

  void _switchTab(int index) {
    if (_currentTab == index) return;
    HapticFeedback.selectionClick();
    setState(() => _currentTab = index);
  }

  @override
  Widget build(BuildContext context) {
    final childKey   = _activeChildName.isEmpty ? '$_activeChildIndex' : _activeChildName;
    final safePadBot = MediaQuery.of(context).padding.bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_currentTab != 0) setState(() => _currentTab = 0);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F5FA),
        // No bottomNavigationBar — we draw our own floating pill in the Stack.
        body: Stack(
          children: [
            // ── Tab content ───────────────────────────────────────────────
            // Bottom padding ensures content is never hidden under the pill.
            Padding(
              padding: EdgeInsets.only(
                  bottom: _kNavHeight + _kNavGap + safePadBot),
              child: IndexedStack(
                index: _currentTab,
                children: [
                  HomeScreen(
                    key: ValueKey('home-$childKey'),
                    parentProfile: _profile,
                    activeChildIndex: _activeChildIndex,
                    onChildChanged: _onChildChanged,
                    onProfileChanged: _onProfileChanged,
                  ),
                  AppUsageScreen(
                    key: ValueKey('controls-$childKey'),
                    parentId: _parentId,
                    childName: _activeChildName,
                  ),
                  DeviceUsageScreen(
                    key: ValueKey('activity-$childKey'),
                    parentId: _parentId,
                    childName: _activeChildName,
                  ),
                  // Bond tab — gamification dashboard. Falls back to a small
                  // placeholder when no child is selected (so the IndexedStack
                  // always has 5 children matching the 5 nav items).
                  _activeChildId.isEmpty
                      ? const _BondTabEmpty(key: ValueKey('bond-empty'))
                      : BondDashboardScreen(
                          key: ValueKey('bond-$childKey'),
                          pairingId: _activeChildId,
                          parentId: _parentId,
                          childId: _activeChildId,
                        ),
                  SettingsScreen(
                    key: const ValueKey('settings'),
                    profile: _profile,
                    onProfileChanged: _onProfileChanged,
                  ),
                ],
              ),
            ),

            // ── Floating nav pill ─────────────────────────────────────────
            Positioned(
              bottom: _kNavGap + safePadBot,
              left:   _kNavHPadding,
              right:  _kNavHPadding,
              child:  _FloatingNavBar(
                currentIndex: _currentTab,
                onTap: (i) {
                  _switchTab(i);
                  // Refresh the badge after the parent visits Bond — they
                  // probably acted on pending requests while there.
                  if (i == 3) _refreshBondPending();
                },
                bondBadgeCount: _bondPendingCount,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Floating nav bar ──────────────────────────────────────────────────────────

class _FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  // Count badge to render over the Bond pill (index 3); 0 = hidden.
  final int bondBadgeCount;

  const _FloatingNavBar({
    required this.currentIndex,
    required this.onTap,
    this.bondBadgeCount = 0,
  });

  static const _items = [
    (icon: Icons.home_outlined,        filled: Icons.home_rounded,        label: 'Home'),
    (icon: Icons.shield_outlined,      filled: Icons.shield_rounded,      label: 'Controls'),
    (icon: Icons.bar_chart_outlined,   filled: Icons.bar_chart_rounded,   label: 'Activity'),
    (icon: Icons.favorite_outline,     filled: Icons.favorite_rounded,    label: 'Bond'),
    (icon: Icons.settings_outlined,    filled: Icons.settings_rounded,    label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _kNavHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withAlpha(20),
            blurRadius: 32,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: _kPurple.withAlpha(18),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: List.generate(_items.length, (i) {
          final item       = _items[i];
          final isSelected = i == currentIndex;
          return _NavPill(
            icon:       item.icon,
            filledIcon: item.filled,
            label:      item.label,
            isSelected: isSelected,
            badge:      i == 3 ? bondBadgeCount : 0,
            onTap:      () => onTap(i),
          );
        }),
      ),
    );
  }
}

// ── Individual nav pill item ──────────────────────────────────────────────────

class _NavPill extends StatelessWidget {
  final IconData icon;
  final IconData filledIcon;
  final String   label;
  final bool     isSelected;
  // Optional red-dot badge with a count overlay (e.g. pending Bond actions).
  // 0 = hidden, 1-9 = number, 10+ = "9+".
  final int      badge;
  final VoidCallback onTap;

  const _NavPill({
    required this.icon,
    required this.filledIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon bubble with optional count badge top-right.
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  width:  46,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _kPurple.withAlpha(22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isSelected ? filledIcon : icon,
                    size:  22,
                    color: isSelected ? _kPurple : const Color(0xFFB0AECA),
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    top: -4,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 2),
                      constraints: const BoxConstraints(
                          minWidth: 16, minHeight: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        badge > 9 ? '9+' : '$badge',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            // Label
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              style: TextStyle(
                fontSize:   10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color:      isSelected ? _kPurple : const Color(0xFFB0AECA),
                letterSpacing: 0.1,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Bond-tab placeholder when no child is selected yet ───────────────────────

class _BondTabEmpty extends StatelessWidget {
  const _BondTabEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF6F5FA),
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.favorite_outline, size: 56, color: Color(0xFFB0AECA)),
              SizedBox(height: 16),
              Text(
                'Add or link a child to start building family bonds.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF6B6789), fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
