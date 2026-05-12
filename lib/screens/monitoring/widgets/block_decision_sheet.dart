import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import 'common.dart';

/// Preset block reasons surfaced in [BlockReasonSheet]. Tailored to parental
/// control — keep this list short so the picker stays one-tap fast.
const List<String> kBlockReasons = [
  'School hours',
  'Bedtime',
  'Too much time',
  'Not appropriate',
  'Punishment',
];

/// Bottom sheet shown before issuing a BLOCK command. Returns the selected
/// reason (string), an empty string when the parent skipped, or null when
/// they dismissed the sheet without committing.
///
/// The reason becomes the label the child sees on the device when they try
/// the app, and the context the parent sees again later in the unblock
/// confirm sheet — so it doubles as a memory aid for considered decisions.
Future<String?> showBlockReasonSheet(
  BuildContext context, {
  required String appName,
  required String childName,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _BlockReasonSheet(
      appName: appName,
      childName: childName,
    ),
  );
}

class _BlockReasonSheet extends StatefulWidget {
  final String appName;
  final String childName;

  const _BlockReasonSheet({
    required this.appName,
    required this.childName,
  });

  @override
  State<_BlockReasonSheet> createState() => _BlockReasonSheetState();
}

class _BlockReasonSheetState extends State<_BlockReasonSheet> {
  String _selected = '';

  @override
  Widget build(BuildContext context) {
    final forChild =
        widget.childName.trim().isEmpty ? '' : ' for ${widget.childName}';
    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            icon: Icons.block_rounded,
            iconColor: AppColors.softRed,
            title: 'Block ${widget.appName}?',
            subtitle: 'Pick a reason$forChild — or skip.',
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kBlockReasons
                .map((r) => _ReasonChip(
                      label: r,
                      selected: _selected == r,
                      onTap: () => setState(
                        () => _selected = _selected == r ? '' : r,
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.secondaryText,
                    side: BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(''),
                  child: const Text(
                    'Skip',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.softRed,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(_selected),
                  child: const Text(
                    'Block',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReasonChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ReasonChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.softRed.withOpacity(0.12)
              : AppColors.lightPurpleTint,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.softRed : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.softRed : AppColors.primaryText,
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet shown before issuing an UNBLOCK command. Returns true when
/// the parent confirms.
///
/// Light-friction by design: a parent on their own phone shouldn't be
/// challenged with PIN/biometric for routine actions. The goal is to catch
/// accidental taps and give the parent a beat to remember why they blocked
/// the app in the first place — not to authenticate them.
Future<bool> showUnblockConfirmSheet(
  BuildContext context, {
  required String appName,
  required String childName,
  required String priorReason,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _UnblockConfirmSheet(
      appName: appName,
      childName: childName,
      priorReason: priorReason,
    ),
  );
  return ok ?? false;
}

class _UnblockConfirmSheet extends StatelessWidget {
  final String appName;
  final String childName;
  final String priorReason;

  const _UnblockConfirmSheet({
    required this.appName,
    required this.childName,
    required this.priorReason,
  });

  @override
  Widget build(BuildContext context) {
    final hasReason = priorReason.trim().isNotEmpty;
    final unblockLabel = childName.trim().isEmpty
        ? 'Unblock'
        : 'Unblock for $childName';

    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            icon: Icons.lock_open_rounded,
            iconColor: kAllowedGreen,
            title: 'Unblock $appName?',
            subtitle: hasReason
                ? 'You originally blocked it for: $priorReason.'
                : 'This app will be available again right away.',
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.secondaryText,
                    side: BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kAllowedGreen,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    unblockLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Shared sheet primitives ──────────────────────────────────────────────────

class _SheetShell extends StatelessWidget {
  final Widget child;

  const _SheetShell({required this.child});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _SheetHeader({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.13),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.secondaryText,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
