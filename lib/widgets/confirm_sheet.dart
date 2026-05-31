import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _kPurple = Color(0xFF7A5AF8);

class ConfirmSheet extends StatefulWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final String confirmLabel;
  final String? cancelLabel;
  final bool isDestructive;
  final Color? confirmColor;

  const ConfirmSheet._({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.confirmLabel,
    this.cancelLabel,
    this.isDestructive = false,
    this.confirmColor,
  });

  /// Shows the sheet and resolves to [true] if the user confirms, [false] otherwise.
  static Future<bool> show(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
    required String confirmLabel,
    String? cancelLabel = 'Cancel',
    bool isDestructive = false,
    Color? confirmColor,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ConfirmSheet._(
        icon: icon,
        iconColor: iconColor,
        title: title,
        description: description,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDestructive: isDestructive,
        confirmColor: confirmColor,
      ),
    );
    return result == true;
  }

  @override
  State<ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<ConfirmSheet> {
  bool _confirmEnabled = false;
  Timer? _enableTimer;

  @override
  void initState() {
    super.initState();
    if (widget.isDestructive) {
      _enableTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => _confirmEnabled = true);
      });
    } else {
      _confirmEnabled = true;
    }
  }

  @override
  void dispose() {
    _enableTimer?.cancel();
    super.dispose();
  }

  void _confirm() {
    if (!_confirmEnabled) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(true);
  }

  void _cancel() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(false);
  }

  Color get _resolvedConfirmColor {
    if (widget.confirmColor != null) return widget.confirmColor!;
    if (widget.isDestructive) return const Color(0xFFE53E3E);
    return _kPurple;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomPad),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFE2DFF0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Icon circle
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: widget.iconColor.withAlpha(22),
              shape: BoxShape.circle,
            ),
            child: Icon(widget.icon, color: widget.iconColor, size: 28),
          ),
          const SizedBox(height: 16),

          // Title
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2D1B69),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),

          // Description
          Text(
            widget.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF9893B4),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),

          // Confirm button
          AnimatedOpacity(
            opacity: _confirmEnabled ? 1.0 : 0.4,
            duration: const Duration(milliseconds: 220),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _confirmEnabled ? _confirm : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _resolvedConfirmColor,
                  disabledBackgroundColor: _resolvedConfirmColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  widget.confirmLabel,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),

          // Cancel button (optional)
          if (widget.cancelLabel != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: TextButton(
                onPressed: _cancel,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9893B4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  widget.cancelLabel!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
