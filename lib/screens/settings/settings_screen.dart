import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/child_profile.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/toast.dart';
import '../../widgets/confirm_sheet.dart';
import '../child_profile/add_child_profile_screen.dart';
import '../child_profile/edit_child_profile_screen.dart';
import '../child_profile/link_device_screen.dart';
import '../login_screen.dart';

// ── palette (matches home / controls) ────────────────────────────────────────
const _kPurple      = Color(0xFF7A5AF8);
const _kDarkTitle   = Color(0xFF2D1B69);
const _kMuted       = Color(0xFF9893B4);
const _kBg          = Color(0xFFF6F5FA);

const _kAvatarBg = <String, Color>{
  'bear':    Color(0xFFF7F1E6),
  'cat':     Color(0xFFEAEDF5),
  'chicken': Color(0xFFFFFAE8),
  'gorilla': Color(0xFFEBF0EE),
  'meerkat': Color(0xFFFFF0E6),
  'panda':   Color(0xFFF2F2F2),
  'rabbit':  Color(0xFFE8F8F3),
};

// ── widget ────────────────────────────────────────────────────────────────────

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final void Function(Map<String, dynamic>)? onProfileChanged;

  const SettingsScreen({
    super.key,
    required this.profile,
    this.onProfileChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _auth = AuthService();
  late Map<String, dynamic> _profile;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
  }

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    if (old.profile != widget.profile) {
      setState(() => _profile = widget.profile);
    }
  }

  // ── helpers ────────────────────────────────────────────────────────────────

  String get _name  => _profile['name']  as String? ?? '';
  String get _email => _profile['email'] as String? ?? '';

  List<dynamic> get _children =>
      (_profile['children'] as List<dynamic>?) ?? [];

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    if (name.isNotEmpty) return name[0].toUpperCase();
    return 'P';
  }

  // ── actions ────────────────────────────────────────────────────────────────

  Future<void> _handleEditProfile() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditNameSheet(
        currentName: _name,
        auth:        _auth,
      ),
    );
    // Refresh profile so the header picks up the new name from Keycloak JWT
    if (mounted) await _refreshProfile();
  }

  Future<void> _handleChangePassword() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChangePasswordSheet(auth: _auth),
    );
  }

  Future<void> _handleLogout() async {
    final ok = await ConfirmSheet.show(
      context,
      icon: Icons.logout_rounded,
      iconColor: AppColors.softRed,
      title: 'Log out?',
      description: "You'll need to sign in again to access your dashboard.",
      confirmLabel: 'Log out',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _loggingOut = true);
    await _auth.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (r) => false,
    );
  }

  Future<void> _handleAddChild() async {
    final result = await Navigator.push<ChildProfile>(
      context,
      MaterialPageRoute(builder: (_) => const AddChildProfileScreen()),
    );
    if (result == null || !mounted) return;
    await _refreshProfile();
  }

  Future<void> _handleChildTap(Map<String, dynamic> child) async {
    final status  = child['status'] as String? ?? 'pending_link';
    if (status == 'disabled') return;

    final profile = ChildProfile.fromJson(child);

    final action = await showModalBottomSheet<_ChildAction>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChildActionSheet(
        childName: profile.name,
        canPair:   status == 'pending_link',
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case _ChildAction.edit:
        final updated = await Navigator.push<ChildProfile>(
          context,
          MaterialPageRoute(builder: (_) => EditChildProfileScreen(child: profile)),
        );
        if (updated != null && mounted) await _refreshProfile();
        break;
      case _ChildAction.pair:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LinkDeviceScreen(child: profile)),
        );
        if (mounted) await _refreshProfile();
        break;
    }
  }

  Future<void> _refreshProfile() async {
    final fresh = await _auth.fetchParentProfile();
    if (fresh == null || !mounted) return;
    final updated = Map<String, dynamic>.from(fresh);
    final rawChildren = fresh['children'];
    updated['children'] =
        rawChildren is List ? List<dynamic>.from(rawChildren) : <dynamic>[];
    setState(() => _profile = updated);
    widget.onProfileChanged?.call(updated);
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: _loggingOut
          ? const Center(
              child: CircularProgressIndicator(color: _kPurple, strokeWidth: 2.5))
          : CustomScrollView(
              slivers: [
                _buildHeader(),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildChildrenSection(),
                      const SizedBox(height: 24),
                      _buildPreferencesSection(),
                      const SizedBox(height: 24),
                      _buildSupportSection(),
                      const SizedBox(height: 32),
                      _buildDangerZone(),
                      const SizedBox(height: 16),
                      Center(
                        child: Text(
                          'Parent Guide v1.0',
                          style: TextStyle(
                            fontSize: 12,
                            color: _kMuted.withAlpha(160),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
    );
  }

  // ── header ─────────────────────────────────────────────────────────────────

  SliverToBoxAdapter _buildHeader() {
    return SliverToBoxAdapter(
      child: Stack(
        children: [
          // Gradient fills the entire stack height
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          // Decorative circles
          Positioned(
            top: -30,
            right: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(13),
              ),
            ),
          ),
          Positioned(
            top: 60,
            right: 60,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(10),
              ),
            ),
          ),
          // Content — determines the Stack's height
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // "Settings" small label top-left
                  Text(
                    'Settings',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withAlpha(160),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Avatar centered
                  GestureDetector(
                    onTap: _handleEditProfile,
                    child: Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withAlpha(35),
                          border: Border.all(
                              color: Colors.white.withAlpha(100), width: 2.5),
                        ),
                        child: Center(
                          child: Text(
                            _initials(_name),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Name centered
                  Text(
                    _name.isNotEmpty ? _name : 'Parent',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  // Email centered
                  if (_email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withAlpha(175),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 16),
                  // "Edit Profile" pill button centered
                  Center(
                    child: GestureDetector(
                      onTap: _handleEditProfile,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: Colors.white.withAlpha(65), width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined,
                                size: 13, color: Colors.white.withAlpha(200)),
                            const SizedBox(width: 5),
                            Text(
                              'Edit Profile',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withAlpha(200),
                              ),
                            ),
                          ],
                        ),
                      ),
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

  // ── children ───────────────────────────────────────────────────────────────

  Widget _buildChildrenSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel('My Children'),
        const SizedBox(height: 12),
        _Card(
          child: Column(
            children: [
              ..._children.asMap().entries.map((e) {
                final child = e.value;
                if (child is! Map<String, dynamic>) return const SizedBox.shrink();
                final isLast = e.key == _children.length - 1;
                return Column(
                  children: [
                    _ChildTile(
                      child: child,
                      onTap: () => _handleChildTap(child),
                    ),
                    if (!isLast)
                      Divider(
                          height: 1,
                          indent: 64,
                          color: const Color(0xFFE4E6EB).withAlpha(180)),
                  ],
                );
              }),
              if (_children.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No children added yet',
                    style: TextStyle(fontSize: 13, color: _kMuted),
                  ),
                ),
              if (_children.isNotEmpty)
                Divider(
                    height: 1, color: const Color(0xFFE4E6EB).withAlpha(180)),
              // Add child row
              _ActionTile(
                icon: Icons.add_rounded,
                iconBg: _kPurple.withAlpha(22),
                iconColor: _kPurple,
                label: 'Add a child',
                onTap: _handleAddChild,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── preferences ────────────────────────────────────────────────────────────

  Widget _buildPreferencesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel('Preferences'),
        const SizedBox(height: 12),
        _Card(
          child: Column(
            children: [
              _ActionTile(
                icon: Icons.lock_outline_rounded,
                iconBg: const Color(0xFFEDE9FF),
                iconColor: _kPurple,
                label: 'Change Password',
                onTap: _handleChangePassword,
              ),
              Divider(
                  height: 1,
                  indent: 64,
                  color: const Color(0xFFE4E6EB).withAlpha(180)),
              _ToggleTile(
                icon: Icons.notifications_outlined,
                iconBg: const Color(0xFFFFF3E0),
                iconColor: const Color(0xFFFF9800),
                label: 'Push notifications',
                value: true,
                onChanged: (_) {},
              ),
              Divider(
                  height: 1,
                  indent: 64,
                  color: const Color(0xFFE4E6EB).withAlpha(180)),
              _ActionTile(
                icon: Icons.translate_rounded,
                iconBg: const Color(0xFFE3F2FD),
                iconColor: const Color(0xFF2196F3),
                label: 'Language',
                trailing: const Text('English',
                    style: TextStyle(
                        fontSize: 13,
                        color: _kMuted,
                        fontWeight: FontWeight.w500)),
                onTap: null,
                showChevron: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── support ────────────────────────────────────────────────────────────────

  Widget _buildSupportSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel('Support & Info'),
        const SizedBox(height: 12),
        _Card(
          child: Column(
            children: [
              _ActionTile(
                icon: Icons.help_outline_rounded,
                iconBg: const Color(0xFFE8F5E9),
                iconColor: const Color(0xFF4CAF50),
                label: 'Help Center',
                onTap: null,
              ),
              Divider(
                  height: 1,
                  indent: 64,
                  color: const Color(0xFFE4E6EB).withAlpha(180)),
              _ActionTile(
                icon: Icons.privacy_tip_outlined,
                iconBg: const Color(0xFFF3E5F5),
                iconColor: const Color(0xFF9C27B0),
                label: 'Privacy Policy',
                onTap: null,
              ),
              Divider(
                  height: 1,
                  indent: 64,
                  color: const Color(0xFFE4E6EB).withAlpha(180)),
              _ActionTile(
                icon: Icons.info_outline_rounded,
                iconBg: const Color(0xFFEDE9FF),
                iconColor: _kPurple,
                label: 'About',
                trailing: const Text('v1.0.0',
                    style: TextStyle(
                        fontSize: 13,
                        color: _kMuted,
                        fontWeight: FontWeight.w500)),
                onTap: null,
                showChevron: false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── danger zone ────────────────────────────────────────────────────────────

  Widget _buildDangerZone() {
    const red = Color(0xFFE53E3E);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'DANGER ZONE',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: red,
              letterSpacing: 0.9,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFF5F5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: red.withAlpha(45)),
          ),
          clipBehavior: Clip.antiAlias,
          child: _ActionTile(
            icon: Icons.logout_rounded,
            iconBg: red.withAlpha(18),
            iconColor: red,
            label: 'Log out',
            labelColor: red,
            onTap: _handleLogout,
          ),
        ),
      ],
    );
  }
}

// ── shared primitives ─────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _kMuted,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x08000000), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _ChildTile extends StatelessWidget {
  final Map<String, dynamic> child;
  final VoidCallback onTap;

  const _ChildTile({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name     = child['name']     as String? ?? 'Child';
    final avatarId = child['avatarId'] as String? ?? '';
    final status   = child['status']   as String? ?? 'pending_link';

    final bgColor = _kAvatarBg[avatarId] ?? const Color(0xFFECEAF5);

    final (statusLabel, statusColor) = switch (status) {
      'active'   => ('Active', const Color(0xFF38A169)),
      'disabled' => ('Disabled', AppColors.softRed),
      _          => ('Pending link', const Color(0xFFD69E2E)),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: status == 'disabled' ? null : onTap,
        splashColor: _kPurple.withAlpha(10),
        highlightColor: _kPurple.withAlpha(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration:
                    BoxDecoration(color: bgColor, shape: BoxShape.circle),
                clipBehavior: Clip.antiAlias,
                child: avatarId.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(5),
                        child: Image.asset('assets/avatars/$avatarId.png',
                            fit: BoxFit.contain),
                      )
                    : const Icon(Icons.person_rounded,
                        size: 22, color: Color(0xFF8A8AA3)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _kDarkTitle,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (status == 'pending_link')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Link →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD69E2E),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final Color? labelColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  const _ActionTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    this.labelColor,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: _kPurple.withAlpha(8),
        highlightColor: _kPurple.withAlpha(5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: labelColor ?? _kDarkTitle,
                  ),
                ),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
              if (showChevron && onTap != null)
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: labelColor ?? _kMuted),
              if (!showChevron || onTap == null)
                const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Edit Name Bottom Sheet ────────────────────────────────────────────────────

class _EditNameSheet extends StatefulWidget {
  final String      currentName;
  final AuthService auth;

  const _EditNameSheet({
    required this.currentName,
    required this.auth,
  });

  @override
  State<_EditNameSheet> createState() => _EditNameSheetState();
}

class _EditNameSheetState extends State<_EditNameSheet> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Name cannot be empty.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    final ok = await widget.auth.updateDisplayName(firstName: name);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.lightImpact();
      Navigator.pop(context);
      AppToast.success(context, 'Name updated successfully');
    } else {
      setState(() { _saving = false; _error = 'Failed to update name. Try again.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFE4E6EB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text('Edit Name',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                  color: _kDarkTitle)),
          const SizedBox(height: 6),
          Text('Your name is shown in the app header.',
              style: TextStyle(fontSize: 13, color: _kMuted)),
          const SizedBox(height: 22),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Display name',
              hintText: 'e.g. Ahmed',
              prefixIcon: const Icon(Icons.person_outline_rounded),
              errorText: _error,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _kPurple, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: _kPurple,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _saving
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Save',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Change Password Bottom Sheet ──────────────────────────────────────────────

class _ChangePasswordSheet extends StatefulWidget {
  final AuthService auth;

  const _ChangePasswordSheet({ required this.auth });

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _currentCtrl  = TextEditingController();
  final _newCtrl      = TextEditingController();
  final _confirmCtrl  = TextEditingController();

  bool _showCurrent = false;
  bool _showNew     = false;
  bool _showConfirm = false;
  bool _saving      = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final current = _currentCtrl.text;
    final next    = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    if (current.isEmpty || next.isEmpty || confirm.isEmpty) {
      setState(() => _error = 'All fields are required.');
      return;
    }
    if (next.length < 6) {
      setState(() => _error = 'New password must be at least 6 characters.');
      return;
    }
    if (next != confirm) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    if (next == current) {
      setState(() => _error = 'New password must be different from current.');
      return;
    }

    setState(() { _saving = true; _error = null; });
    final result = await widget.auth.changePassword(
      currentPassword: current,
      newPassword:     next,
    );
    if (!mounted) return;
    if (result['success'] == true) {
      HapticFeedback.lightImpact();
      Navigator.pop(context);
      AppToast.success(context, 'Password changed successfully');
    } else {
      setState(() {
        _saving = false;
        _error  = result['message'] as String? ?? 'Failed to change password.';
      });
    }
  }

  Widget _passwordField({
    required TextEditingController ctrl,
    required String label,
    required bool show,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller:  ctrl,
      obscureText: !show,
      decoration:  InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          onPressed: onToggle,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _kPurple, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFE4E6EB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text('Change Password',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                  color: _kDarkTitle)),
          const SizedBox(height: 6),
          Text('Enter your current password to confirm the change.',
              style: TextStyle(fontSize: 13, color: _kMuted)),
          const SizedBox(height: 22),
          _passwordField(
            ctrl: _currentCtrl, label: 'Current password',
            show: _showCurrent,
            onToggle: () => setState(() => _showCurrent = !_showCurrent),
          ),
          const SizedBox(height: 14),
          _passwordField(
            ctrl: _newCtrl, label: 'New password',
            show: _showNew,
            onToggle: () => setState(() => _showNew = !_showNew),
          ),
          const SizedBox(height: 14),
          _passwordField(
            ctrl: _confirmCtrl, label: 'Confirm new password',
            show: _showConfirm,
            onToggle: () => setState(() => _showConfirm = !_showConfirm),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.error_outline_rounded, size: 16,
                  color: AppColors.softRed),
              const SizedBox(width: 6),
              Expanded(child: Text(_error!,
                  style: const TextStyle(fontSize: 13, color: AppColors.softRed))),
            ]),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: _kPurple,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _saving
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Update Password',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Child action bottom sheet ────────────────────────────────────────────────
enum _ChildAction { edit, pair }

class _ChildActionSheet extends StatelessWidget {
  final String childName;
  final bool   canPair;

  const _ChildActionSheet({
    required this.childName,
    required this.canPair,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFE4E6EB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              childName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kDarkTitle,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'What would you like to do?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: _kMuted,
              ),
            ),
            const SizedBox(height: 20),
            _SheetAction(
              icon:      Icons.edit_outlined,
              iconBg:    const Color(0xFFEDE9FF),
              iconColor: _kPurple,
              label:     'Edit profile',
              onTap:     () => Navigator.pop(context, _ChildAction.edit),
            ),
            if (canPair) ...[
              const SizedBox(height: 10),
              _SheetAction(
                icon:      Icons.link_rounded,
                iconBg:    const Color(0xFFFFF8E1),
                iconColor: const Color(0xFFD69E2E),
                label:     'Pair device',
                onTap:     () => Navigator.pop(context, _ChildAction.pair),
              ),
            ],
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _kMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final IconData     icon;
  final Color        iconBg;
  final Color        iconColor;
  final String       label;
  final VoidCallback onTap;

  const _SheetAction({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF6F5FA),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _kDarkTitle,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 20, color: _kMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _kDarkTitle,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              onChanged(v);
            },
            activeTrackColor: _kPurple,
          ),
        ],
      ),
    );
  }
}
