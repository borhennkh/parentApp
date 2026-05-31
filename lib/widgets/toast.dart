import 'dart:async';
import 'package:flutter/material.dart';

enum _ToastType { success, error, info }

class AppToast {
  static OverlayEntry? _current;

  static void success(BuildContext context, String message) =>
      _show(context, message, _ToastType.success);

  static void error(BuildContext context, String message) =>
      _show(context, message, _ToastType.error);

  static void info(BuildContext context, String message) =>
      _show(context, message, _ToastType.info);

  static void _show(BuildContext context, String message, _ToastType type) {
    _current?.remove();
    _current = null;

    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => Material(
        type: MaterialType.transparency,
        child: _ToastWidget(
          message: message,
          type: type,
          onDismiss: () {
            entry.remove();
            _current = null;
          },
        ),
      ),
    );

    _current = entry;
    overlay.insert(entry);
  }
}

class _ToastWidget extends StatefulWidget {
  final String message;
  final _ToastType type;
  final VoidCallback onDismiss;

  const _ToastWidget({
    required this.message,
    required this.type,
    required this.onDismiss,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _slideAnim;
  late final Animation<double> _fadeAnim;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnim = Tween<double>(begin: -64, end: 0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0, 0.6)),
    );

    _ctrl.forward();
    _timer = Timer(const Duration(milliseconds: 2600), _dismiss);
  }

  Future<void> _dismiss() async {
    _timer?.cancel();
    if (!mounted) return;
    await _ctrl.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  // ── visual config per type ────────────────────────────────────────────────

  Color get _accentColor => switch (widget.type) {
        _ToastType.success => const Color(0xFF38A169),
        _ToastType.error   => const Color(0xFFE53E3E),
        _ToastType.info    => const Color(0xFF7A5AF8),
      };

  IconData get _icon => switch (widget.type) {
        _ToastType.success => Icons.check_circle_rounded,
        _ToastType.error   => Icons.error_rounded,
        _ToastType.info    => Icons.info_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top + 14;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) => Positioned(
        top: topPad + _slideAnim.value,
        left: 0,
        right: 0,
        child: Opacity(opacity: _fadeAnim.value, child: child),
      ),
      child: GestureDetector(
        onTap: _dismiss,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: _accentColor.withAlpha(38),
                      blurRadius: 24,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: const Color(0xFF000000).withAlpha(14),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left accent bar
                      Container(
                        width: 4,
                        decoration: BoxDecoration(
                          color: _accentColor,
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Icon
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Icon(_icon, color: _accentColor, size: 18),
                      ),
                      const SizedBox(width: 10),
                      // Message
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 2),
                          child: Text(
                            widget.message,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2D1B69),
                              height: 1.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
