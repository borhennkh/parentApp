import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import 'common.dart';

/// Layer 2: state picker that lets the parent move an app between Allowed,
/// Limited, and Blocked. Returns the picked [AppState] or null on dismiss.
///
/// The picker itself does NOT mutate anything — it just communicates intent.
/// Routing into the reason sheet (for Blocked) or the Set Limits sheet (for
/// Limited) is the caller's job, so this widget stays orchestration-free.
Future<AppState?> showStatePickerSheet(
  BuildContext context, {
  required String appName,
  required String childName,
  required AppState current,
}) {
  return showModalBottomSheet<AppState>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _StatePickerSheet(
      appName: appName,
      childName: childName,
      current: current,
    ),
  );
}

class _StatePickerSheet extends StatelessWidget {
  final String appName;
  final String childName;
  final AppState current;

  const _StatePickerSheet({
    required this.appName,
    required this.childName,
    required this.current,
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
            icon: Icons.tune_rounded,
            iconColor: AppColors.deepPurple,
            title: appName,
            subtitle: 'How should this app behave$forChild?',
          ),
          const SizedBox(height: 18),
          _StateOption(
            state: AppState.allowed,
            current: current,
            description: 'No restrictions — works normally.',
            onTap: () => Navigator.of(context).pop(AppState.allowed),
          ),
          const SizedBox(height: 8),
          _StateOption(
            state: AppState.limited,
            current: current,
            description: 'Works within a daily budget or allowed hours.',
            onTap: () => Navigator.of(context).pop(AppState.limited),
          ),
          const SizedBox(height: 8),
          _StateOption(
            state: AppState.blocked,
            current: current,
            description: 'Cannot be opened at all.',
            onTap: () => Navigator.of(context).pop(AppState.blocked),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _StateOption extends StatelessWidget {
  final AppState state;
  final AppState current;
  final String description;
  final VoidCallback onTap;

  const _StateOption({
    required this.state,
    required this.current,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = styleOf(state);
    final isCurrent = state == current;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: isCurrent
                ? style.color.withOpacity(0.08)
                : AppColors.lightPurpleTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurrent ? style.color : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: style.color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(style.icon, size: 18, color: style.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          style.label,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: style.color,
                            letterSpacing: -0.1,
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          Text(
                            '· current',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: style.color.withOpacity(0.75),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.secondaryText,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.secondaryText, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Set Limits sheet ─────────────────────────────────────────────────────────

/// Result of [showSetLimitsSheet]. All three values may be null. A null value
/// means "not part of the rule" — e.g. an hours-only limit has [dailyMinutes]
/// null. When all three are null the parent effectively cleared the limit;
/// the caller should handle that as "exit Limited state".
class LimitConfig {
  final int? dailyMinutes;
  final int? allowedStartHour;
  final int? allowedEndHour;

  const LimitConfig({
    this.dailyMinutes,
    this.allowedStartHour,
    this.allowedEndHour,
  });

  bool get isEmpty =>
      dailyMinutes == null &&
      allowedStartHour == null &&
      allowedEndHour == null;
}

/// Available time-budget presets, in minutes. Kept as a fixed set so the
/// parent makes a single tap rather than fiddling with sliders.
const List<int> kTimeBudgetPresetsMin = [15, 30, 45, 60, 90, 120, 180];

String formatBudgetMinutes(int m) {
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final rem = m % 60;
  if (rem == 0) return '${h}h';
  return '${h}h ${rem}m';
}

String formatHour(int h) {
  // 24h clock: 0 → "00:00", 24 → "24:00" (i.e. midnight at end of day).
  final hh = h.toString().padLeft(2, '0');
  return '$hh:00';
}

Future<LimitConfig?> showSetLimitsSheet(
  BuildContext context, {
  required String appName,
  required String childName,
  int? initialMinutes,
  int? initialStartHour,
  int? initialEndHour,
}) {
  return showModalBottomSheet<LimitConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SetLimitsSheet(
      appName: appName,
      childName: childName,
      initialMinutes: initialMinutes,
      initialStartHour: initialStartHour,
      initialEndHour: initialEndHour,
    ),
  );
}

class _SetLimitsSheet extends StatefulWidget {
  final String appName;
  final String childName;
  final int? initialMinutes;
  final int? initialStartHour;
  final int? initialEndHour;

  const _SetLimitsSheet({
    required this.appName,
    required this.childName,
    this.initialMinutes,
    this.initialStartHour,
    this.initialEndHour,
  });

  @override
  State<_SetLimitsSheet> createState() => _SetLimitsSheetState();
}

class _SetLimitsSheetState extends State<_SetLimitsSheet> {
  late bool _budgetOn;
  late int _budgetMinutes;
  late bool _hoursOn;
  late int _startHour;
  late int _endHour;

  @override
  void initState() {
    super.initState();
    _budgetOn = widget.initialMinutes != null;
    _budgetMinutes = widget.initialMinutes ?? 60;
    _hoursOn = widget.initialStartHour != null || widget.initialEndHour != null;
    _startHour = widget.initialStartHour ?? 16;
    _endHour = widget.initialEndHour ?? 19;
  }

  bool get _canSave => _budgetOn || _hoursOn;

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            icon: Icons.timer_outlined,
            iconColor: kLimitedAmber,
            title: 'Limit ${widget.appName}',
            subtitle: 'Pick at least one rule — daily budget, allowed hours, or both.',
          ),
          const SizedBox(height: 18),
          _RuleSection(
            label: 'Daily time budget',
            enabled: _budgetOn,
            onToggle: (v) => setState(() => _budgetOn = v),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kTimeBudgetPresetsMin
                  .map((m) => _PresetChip(
                        label: formatBudgetMinutes(m),
                        selected: _budgetOn && _budgetMinutes == m,
                        onTap: !_budgetOn
                            ? null
                            : () => setState(() => _budgetMinutes = m),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          _RuleSection(
            label: 'Allowed hours',
            enabled: _hoursOn,
            onToggle: (v) => setState(() => _hoursOn = v),
            child: Row(
              children: [
                Expanded(
                  child: _HourPicker(
                    label: 'From',
                    value: _startHour,
                    enabled: _hoursOn,
                    allow24: false,
                    onChanged: (v) => setState(() {
                      _startHour = v;
                      if (_endHour <= _startHour) _endHour = _startHour + 1;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HourPicker(
                    label: 'To',
                    value: _endHour,
                    enabled: _hoursOn,
                    allow24: true,
                    minHour: _startHour + 1,
                    onChanged: (v) => setState(() => _endHour = v),
                  ),
                ),
              ],
            ),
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
                    backgroundColor: kLimitedAmber,
                    disabledBackgroundColor:
                        kLimitedAmber.withOpacity(0.35),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: !_canSave
                      ? null
                      : () => Navigator.of(context).pop(LimitConfig(
                            dailyMinutes: _budgetOn ? _budgetMinutes : null,
                            allowedStartHour: _hoursOn ? _startHour : null,
                            allowedEndHour: _hoursOn ? _endHour : null,
                          )),
                  child: const Text(
                    'Save limit',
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

class _RuleSection extends StatelessWidget {
  final String label;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final Widget child;

  const _RuleSection({
    required this.label,
    required this.enabled,
    required this.onToggle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.lightPurpleTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: enabled
                        ? AppColors.primaryText
                        : AppColors.secondaryText,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.85,
                child: Switch(
                  value: enabled,
                  onChanged: onToggle,
                  activeColor: Colors.white,
                  activeTrackColor: kLimitedAmber,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor:
                      AppColors.secondaryText.withOpacity(0.3),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: enabled ? 1.0 : 0.45,
            child: IgnorePointer(
              ignoring: !enabled,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _PresetChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? kLimitedAmber.withOpacity(0.16)
              : AppColors.cardWhite,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? kLimitedAmber : AppColors.border,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? kLimitedAmber : AppColors.primaryText,
          ),
        ),
      ),
    );
  }
}

class _HourPicker extends StatelessWidget {
  final String label;
  final int value;
  final bool enabled;
  final bool allow24;
  final int minHour;
  final ValueChanged<int> onChanged;

  const _HourPicker({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.allow24 = false,
    this.minHour = 0,
  });

  @override
  Widget build(BuildContext context) {
    final maxHour = allow24 ? 24 : 23;
    final items = <int>[
      for (int h = minHour; h <= maxHour; h++) h,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppColors.secondaryText.withOpacity(enabled ? 1.0 : 0.7),
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: items.contains(value) ? value : items.first,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: AppColors.secondaryText),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
              onChanged: !enabled ? null : (v) {
                if (v != null) onChanged(v);
              },
              items: items
                  .map((h) => DropdownMenuItem<int>(
                        value: h,
                        child: Text(formatHour(h)),
                      ))
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Shared sheet primitives (kept local; mirror block_decision_sheet.dart) ──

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
