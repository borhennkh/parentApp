import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../models/child_profile.dart';
import '../../services/child_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────
const _kPrimary  = Color(0xFF7A5AF8);
const _kBg       = Color(0xFFFFFFFF);
const _kTextDark = Color(0xFF2D1B69);
const _kTextSoft = Color(0xFF9893B4);
const _kSurface  = Color(0xFFF6F5FA);
const _kBorder   = Color(0xFFECEAF5);

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class LinkDeviceScreen extends StatefulWidget {
  final ChildProfile child;

  const LinkDeviceScreen({super.key, required this.child});

  @override
  State<LinkDeviceScreen> createState() => _LinkDeviceScreenState();
}

class _LinkDeviceScreenState extends State<LinkDeviceScreen>
    with TickerProviderStateMixin {

  int _selectedTab = 0;

  late final AnimationController _entryCtrl;
  late final Animation<double>   _entryFade;
  late final Animation<Offset>   _entrySlide;

  late final AnimationController _tabCtrl;
  late final Animation<double>   _tabFade;

  double _buttonScale = 1.0;
  OverlayEntry? _toastEntry;

  String? _code;
  String? _sessionId;
  DateTime? _expiresAt;
  int _secondsRemaining = 0;
  bool _isLoading = false;
  bool _pairingComplete = false;
  String? _errorMessage;
  String? _statusMessage;
  int _pollFailureCount = 0;
  Timer? _countdownTimer;
  Timer? _pollTimer;
  final _service = ChildService();

  @override
  void initState() {
    super.initState();

    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _entryFade = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut);
    _entrySlide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut));
    _entryCtrl.forward();

    _tabCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _tabFade = CurvedAnimation(parent: _tabCtrl, curve: Curves.easeInOut);
    _tabCtrl.value = 1.0;

    _initiateSession();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    _entryCtrl.dispose();
    _tabCtrl.dispose();
    _toastEntry?.remove();
    super.dispose();
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  void _switchTab(int index) async {
    if (index == _selectedTab) return;
    await _tabCtrl.reverse();
    if (mounted) setState(() => _selectedTab = index);
    _tabCtrl.forward();
  }

  Future<void> _initiateSession() async {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    if (!mounted) return;
    if (_isLoading) return;
    setState(() {
      _isLoading       = true;
      _errorMessage    = null;
      _statusMessage   = null;
      _pairingComplete = false;
    });
    try {
      final session = await _service.initiateSession(widget.child.id);
      if (!mounted) return;
      setState(() {
        _sessionId = session.sessionId;
        _code = session.code;
        _expiresAt = session.expiresAt;
        _isLoading = false;
      });
      _startCountdown();
      _startPolling();
    } on InitiateSessionException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not get code. Tap to retry.';
      });
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _updateSecondsRemaining();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateSecondsRemaining();
    });
  }

  void _updateSecondsRemaining() {
    if (!mounted || _expiresAt == null) return;
    final remaining = _expiresAt!.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _countdownTimer?.cancel();
      setState(() => _secondsRemaining = 0);
    } else {
      setState(() => _secondsRemaining = remaining);
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollFailureCount = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted) {
        _pollTimer?.cancel();
        return;
      }
      try {
        final status = await _service.getPairingStatus(widget.child.id);
        if (!mounted) return;
        _pollFailureCount = 0;
        if (status.isPairingComplete) {
          _pollTimer?.cancel();
          _countdownTimer?.cancel();
          setState(() => _pairingComplete = true);
          await Future.delayed(const Duration(milliseconds: 1800));
          if (mounted) Navigator.pop(context, widget.child);
        } else if (status.isSessionExpired && _secondsRemaining <= 0 && _expiresAt != null) {
          _pollTimer?.cancel();
          setState(() => _statusMessage = 'Code expired — getting a new one…');
          await Future.delayed(const Duration(milliseconds: 800));
          _initiateSession();
        }
      } catch (_) {
        _pollFailureCount++;
        if (_pollFailureCount >= 3 && mounted) {
          setState(() {
            _errorMessage = 'Connection lost — tap to retry.';
          });
          _pollTimer?.cancel();
        }
      }
    });
  }

  void _copyCode() {
    if (_code == null) return;
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: _code!));
    _showToast('Code copied');
  }

  void _showToast(String message) {
    _toastEntry?.remove();
    _toastEntry = OverlayEntry(
      builder: (_) => _Toast(
        message: message,
        onDone: () {
          _toastEntry?.remove();
          _toastEntry = null;
        },
      ),
    );
    Overlay.of(context).insert(_toastEntry!);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: FadeTransition(
        opacity: _entryFade,
        child: SlideTransition(
          position: _entrySlide,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (_pairingComplete)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF388E3C).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: const Color(0xFF388E3C).withOpacity(0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 18, color: Color(0xFF388E3C)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Device linked successfully! You're all set.",
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF388E3C),
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  _buildIllustration(),
                  const SizedBox(height: 16),
                  _buildTitleSection(),
                  const SizedBox(height: 20),
                  _buildSegmentedControl(),
                  const SizedBox(height: 14),
                  _buildTabContent(),
                  const SizedBox(height: 20),
                  _buildPrimaryButton(),
                  const SizedBox(height: 32),
                  _buildInstructions(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── App bar ───────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kBg,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withOpacity(0.06),
      centerTitle: true,
      leading: GestureDetector(
        onTap: () => Navigator.pop(context),
        behavior: HitTestBehavior.opaque,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: _kTextDark,
          ),
        ),
      ),
      title: const Text(
        'Link Child Device',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: _kTextDark,
          letterSpacing: -0.1,
        ),
      ),
    );
  }

  // ── Illustration ──────────────────────────────────────────────────────────

  Widget _buildIllustration() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 126),
        child: Image.asset(
          'assets/icons/linkdevice.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  // ── Title section ─────────────────────────────────────────────────────────

  Widget _buildTitleSection() {
    return const Column(
      children: [
        Text(
          "Connect Your Child's Device",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: _kTextDark,
            letterSpacing: -0.3,
            height: 1.25,
          ),
        ),
        SizedBox(height: 8),
        Text(
          "Install SmartScreens on your child's phone and enter the code below.",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: _kTextSoft,
          ),
        ),
      ],
    );
  }

  // ── Segmented control ─────────────────────────────────────────────────────

  Widget _buildSegmentedControl() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        children: [
          _buildTabPill(index: 0, label: 'Code'),
          _buildTabPill(index: 1, label: 'QR Code'),
        ],
      ),
    );
  }

  Widget _buildTabPill({required int index, required String label}) {
    final active = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => _switchTab(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.07),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? _kPrimary : _kTextSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Tab content ───────────────────────────────────────────────────────────

  Widget _buildTabContent() {
    return FadeTransition(
      opacity: _tabFade,
      child: _selectedTab == 0 ? _buildCodeCard() : _buildQrCard(),
    );
  }

  Widget _buildCodeCard() {
    return GestureDetector(
      onTap: _copyCode,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _kBorder),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7A5AF8).withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            if (_statusMessage != null && !_isLoading && _errorMessage == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _statusMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFF9A825),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: _kPrimary,
                ),
              )
            else if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFFD32F2F),
                    height: 1.4,
                  ),
                ),
              )
            else ...[
              Text(
                _code!,
                style: const TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  color: _kTextDark,
                  letterSpacing: 12,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.access_time_rounded,
                      size: 13, color: _kTextSoft),
                  const SizedBox(width: 4),
                  Text(
                    _secondsRemaining > 0
                        ? 'Expires in $_secondsRemaining seconds'
                        : 'Code expired',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _secondsRemaining > 0
                          ? _kTextSoft
                          : const Color(0xFFD32F2F),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.copy_outlined,
                      size: 12, color: _kTextSoft.withOpacity(0.6)),
                  const SizedBox(width: 4),
                  Text(
                    'Tap to copy',
                    style: TextStyle(
                        fontSize: 12, color: _kTextSoft.withOpacity(0.6)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton.icon(
                onPressed: _isLoading ? null : _initiateSession,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'Generate New Code',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kPrimary,
                  side: BorderSide(
                    color: _kPrimary.withOpacity(0.4),
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrCard() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 200,
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kBorder),
          ),
          child: Center(
            child: Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kBorder, width: 1.5),
              ),
              child: _code != null
                  ? QrImageView(
                      data: _code!,
                      version: QrVersions.auto,
                      size: 148.0,
                    )
                  : const SizedBox(
                      width: 148,
                      height: 148,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: _kPrimary,
                        ),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Scan this code from the SmartScreens child app.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: _kTextSoft, height: 1.4),
        ),
      ],
    );
  }

  // ── Primary button ────────────────────────────────────────────────────────

  Widget _buildPrimaryButton() {
    return GestureDetector(
      onTapDown: (_)  => setState(() => _buttonScale = 0.97),
      onTapUp: (_)    => setState(() => _buttonScale = 1.0),
      onTapCancel: () => setState(() => _buttonScale = 1.0),
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.pop(context, widget.child);
      },
      child: AnimatedScale(
        scale: _buttonScale,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: _kPrimary,
            borderRadius: BorderRadius.circular(27),
          ),
          child: const Center(
            child: Text(
              "I've Installed the App",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Supporting instructions ───────────────────────────────────────────────

  Widget _buildInstructions() {
    const steps = [
      "Install SmartScreens on your child's device",
      'Open the app and select "Link to Parent"',
      'Enter the code shown above',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'HOW TO LINK',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _kTextSoft,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 14),
        ...steps.asMap().entries.map((e) {
          final isLast = e.key == steps.length - 1;
          return Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _kPrimary.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '${e.key + 1}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _kPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    e.value,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF5E5A7A),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Toast overlay
// ─────────────────────────────────────────────────────────────────────────────
class _Toast extends StatefulWidget {
  final String message;
  final VoidCallback onDone;

  const _Toast({required this.message, required this.onDone});

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();

    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (mounted) await _ctrl.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 80,
      left: 0,
      right: 0,
      child: FadeTransition(
        opacity: _fade,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFF2D1B69).withOpacity(0.92),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded,
                    size: 14, color: Colors.white),
                const SizedBox(width: 7),
                Text(
                  widget.message,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
