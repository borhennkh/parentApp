import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';

/// Horizontal scroll strip of saved routines + "Save…" button. Sits above the
/// app list so switching routines is a one-tap action from the parent's main
/// working surface.
///
/// The strip is layout-only — applying a routine, confirming, saving the
/// current state, and deleting all bubble up via callbacks so the screen
/// can own the state transitions and optimistic reloads.
class RoutinesStrip extends StatelessWidget {
  final List<Routine> routines;
  final String? applyingRoutineId;
  final VoidCallback onSaveCurrent;
  final VoidCallback onManage;
  final Future<void> Function(Routine) onApply;

  const RoutinesStrip({
    super.key,
    required this.routines,
    required this.applyingRoutineId,
    required this.onSaveCurrent,
    required this.onManage,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                for (final r in routines) ...[
                  _RoutineChip(
                    name: r.name,
                    loading: applyingRoutineId == r.id,
                    onTap: () => onApply(r),
                  ),
                  const SizedBox(width: 8),
                ],
                _SaveChip(onTap: onSaveCurrent),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ManageButton(onTap: onManage, enabled: routines.isNotEmpty),
        ],
      ),
    );
  }
}

class _RoutineChip extends StatelessWidget {
  final String name;
  final bool loading;
  final VoidCallback onTap;

  const _RoutineChip({
    required this.name,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: loading ? null : () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) ...[
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.deepPurple,
                ),
              ),
              const SizedBox(width: 7),
            ] else ...[
              const Icon(Icons.auto_awesome_rounded,
                  size: 13, color: AppColors.deepPurple),
              const SizedBox(width: 6),
            ],
            Text(
              name,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveChip extends StatelessWidget {
  final VoidCallback onTap;

  const _SaveChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.deepPurple.withOpacity(0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.deepPurple.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.add_rounded, size: 15, color: AppColors.deepPurple),
            SizedBox(width: 4),
            Text(
              'Save current',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.deepPurple,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool enabled;

  const _ManageButton({required this.onTap, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Manage routines',
      icon: Icon(
        Icons.tune_rounded,
        size: 20,
        color: enabled ? AppColors.deepPurple : AppColors.secondaryText,
      ),
      onPressed: enabled ? onTap : null,
    );
  }
}

// ── Sheets ───────────────────────────────────────────────────────────────

/// "Apply [name]?" confirmation. Exists mostly so the parent can back out of
/// a mistouch — applying rewrites the entire device state, which is
/// recoverable (there's always another routine to tap) but still worth a
/// confirmation beat.
Future<bool> showApplyRoutineSheet(
  BuildContext context, {
  required String routineName,
  required String childName,
  required int ruleCount,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ApplyRoutineSheet(
      routineName: routineName,
      childName: childName,
      ruleCount: ruleCount,
    ),
  );
  return ok ?? false;
}

class _ApplyRoutineSheet extends StatelessWidget {
  final String routineName;
  final String childName;
  final int ruleCount;

  const _ApplyRoutineSheet({
    required this.routineName,
    required this.childName,
    required this.ruleCount,
  });

  @override
  Widget build(BuildContext context) {
    final forChild =
        childName.trim().isEmpty ? '' : ' for $childName';
    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            icon: Icons.auto_awesome_rounded,
            iconColor: AppColors.deepPurple,
            title: 'Apply $routineName?',
            subtitle: ruleCount == 0
                ? 'This will reset every app to Allowed$forChild.'
                : 'This will apply $ruleCount rule${ruleCount == 1 ? '' : 's'}$forChild and reset other apps to Allowed.',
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
                    backgroundColor: AppColors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text(
                    'Apply',
                    style: TextStyle(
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

/// "Save current state as…" name prompt. Snapshots every non-Allowed app on
/// the device (done at the callsite — we just collect the name here).
Future<String?> showSaveRoutineSheet(
  BuildContext context, {
  required int ruleCount,
}) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SaveRoutineSheet(ruleCount: ruleCount),
  );
}

class _SaveRoutineSheet extends StatefulWidget {
  final int ruleCount;

  const _SaveRoutineSheet({required this.ruleCount});

  @override
  State<_SaveRoutineSheet> createState() => _SaveRoutineSheetState();
}

class _SaveRoutineSheetState extends State<_SaveRoutineSheet> {
  final _ctrl = TextEditingController();
  String _name = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            icon: Icons.bookmark_add_rounded,
            iconColor: AppColors.deepPurple,
            title: 'Save as routine',
            subtitle: widget.ruleCount == 0
                ? 'Current state has no restrictions — saving anyway will create an "Everything allowed" routine.'
                : 'Captures ${widget.ruleCount} app rule${widget.ruleCount == 1 ? '' : 's'} plus "reset everything else".',
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            maxLength: 40,
            onChanged: (v) => setState(() => _name = v),
            decoration: InputDecoration(
              hintText: 'e.g. School week, Weekend, Bedtime',
              counterText: '',
              filled: true,
              fillColor: AppColors.lightPurpleTint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
          ),
          const SizedBox(height: 16),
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
                  onPressed: () => Navigator.of(context).pop(),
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
                    backgroundColor: AppColors.deepPurple,
                    disabledBackgroundColor:
                        AppColors.deepPurple.withOpacity(0.35),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _name.trim().isEmpty
                      ? null
                      : () => Navigator.of(context).pop(_name.trim()),
                  child: const Text(
                    'Save',
                    style: TextStyle(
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

/// Manage routines sheet — list + delete. Rename lives inside the existing
/// save flow (saving with the same name UPSERTs) so we don't need another
/// dialog here.
Future<void> showManageRoutinesSheet(
  BuildContext context, {
  required List<Routine> routines,
  required Future<void> Function(Routine) onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) =>
        _ManageRoutinesSheet(routines: routines, onDelete: onDelete),
  );
}

class _ManageRoutinesSheet extends StatefulWidget {
  final List<Routine> routines;
  final Future<void> Function(Routine) onDelete;

  const _ManageRoutinesSheet({
    required this.routines,
    required this.onDelete,
  });

  @override
  State<_ManageRoutinesSheet> createState() => _ManageRoutinesSheetState();
}

class _ManageRoutinesSheetState extends State<_ManageRoutinesSheet> {
  late List<Routine> _local = List.of(widget.routines);
  String _deleting = '';

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _SheetHeader(
            icon: Icons.tune_rounded,
            iconColor: AppColors.deepPurple,
            title: 'Manage routines',
            subtitle: 'Tap the trash icon to delete. '
                'To edit a routine, save the current state with the same name.',
          ),
          const SizedBox(height: 16),
          if (_local.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No routines yet.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            )
          else
            ..._local.map(
              (r) => _RoutineRow(
                routine: r,
                busy: _deleting == r.id,
                onDelete: () async {
                  setState(() => _deleting = r.id);
                  await widget.onDelete(r);
                  if (!mounted) return;
                  setState(() {
                    _deleting = '';
                    _local = _local.where((x) => x.id != r.id).toList();
                  });
                },
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _RoutineRow extends StatelessWidget {
  final Routine routine;
  final bool busy;
  final VoidCallback onDelete;

  const _RoutineRow({
    required this.routine,
    required this.busy,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.deepPurple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                size: 16, color: AppColors.deepPurple),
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
                const SizedBox(height: 1),
                Text(
                  '${routine.rules.length} rule${routine.rules.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          if (busy)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.softRed,
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.softRed, size: 20),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

// ── Shared sheet primitives (match block_decision_sheet / app_state_sheets) ──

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
