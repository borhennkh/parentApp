import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/monitoring_service.dart';

// ── palette ───────────────────────────────────────────────────────────────────
const _kPurple    = Color(0xFF7A5AF8);
const _kDark      = Color(0xFF2D1B69);
const _kMuted     = Color(0xFF9893B4);
const _kBg        = Color(0xFFF6F5FA);
const _kGreen     = Color(0xFF38A169);
const _kOrange    = Color(0xFFED8936);

// ── Presets ───────────────────────────────────────────────────────────────────
const _kTimePresets = [
  (label: '30m',  minutes: 30),
  (label: '1h',   minutes: 60),
  (label: '1.5h', minutes: 90),
  (label: '2h',   minutes: 120),
  (label: '3h',   minutes: 180),
  (label: '4h',   minutes: 240),
  (label: '6h',   minutes: 360),
  (label: '8h',   minutes: 480),
];

// ── helpers ───────────────────────────────────────────────────────────────────

String _fmtMinutes(int minutes) {
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

String _fmtHour(int h) {
  if (h == 0)  return '12 AM';
  if (h < 12)  return '$h AM';
  if (h == 12) return '12 PM';
  if (h == 24) return '12 AM';
  return '${h - 12} PM';
}

// ── Screen ────────────────────────────────────────────────────────────────────

class ScreenTimeScreen extends StatefulWidget {
  final String parentId;
  final String childName;

  const ScreenTimeScreen({
    super.key,
    required this.parentId,
    required this.childName,
  });

  @override
  State<ScreenTimeScreen> createState() => _ScreenTimeScreenState();
}

class _ScreenTimeScreenState extends State<ScreenTimeScreen> {
  final _svc = MonitoringService();

  DjangoDevice? _device;
  DeviceSchedule? _schedule;

  bool _loading = true;
  bool _saving  = false;

  // form state
  bool   _dailyLimitOn   = false;
  int    _dailyMinutes   = 120;
  bool   _activeHoursOn  = false;
  int    _startHour      = 7;
  int    _endHour        = 21;
  String _appliesTo      = 'all';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  // ── data ──────────────────────────────────────────────────────────────────

  Future<void> _bootstrap() async {
    final devices = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;

    DjangoDevice? dev;
    if (devices.isNotEmpty) {
      final name  = widget.childName.toLowerCase();
      final match = devices.where((d) => (d.childName ?? '').toLowerCase() == name);
      dev = match.isNotEmpty ? match.first : devices.first;
    }

    DeviceSchedule? sched;
    if (dev != null) {
      sched = await _svc.fetchDeviceSchedule(dev.deviceId);
    }

    if (!mounted) return;
    setState(() {
      _device   = dev;
      _schedule = sched;
      _loading  = false;
      if (sched != null) _applyScheduleToForm(sched);
    });
  }

  void _applyScheduleToForm(DeviceSchedule s) {
    _dailyLimitOn  = s.hasDailyLimit;
    _dailyMinutes  = s.dailyMinutes ?? 120;
    _activeHoursOn = s.hasActiveHours;
    _startHour     = s.allowedStartHour ?? 7;
    _endHour       = s.allowedEndHour   ?? 21;
    _appliesTo     = s.appliesTo;
  }

  Future<void> _save() async {
    final dev = _device;
    if (dev == null) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();

    final result = await _svc.upsertDeviceSchedule(
      deviceId:         dev.deviceId,
      dailyMinutes:     _dailyLimitOn  ? _dailyMinutes : null,
      allowedStartHour: _activeHoursOn ? _startHour    : null,
      allowedEndHour:   _activeHoursOn ? _endHour      : null,
      appliesTo:        _appliesTo,
    );

    if (!mounted) return;
    setState(() {
      _saving   = false;
      _schedule = result;
    });
    _showBanner(result != null ? 'Schedule saved' : 'Could not save — try again', isError: result == null);
  }

  Future<void> _clearSchedule() async {
    final dev = _device;
    if (dev == null) return;
    final ok = await _svc.clearDeviceSchedule(dev.deviceId);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _schedule      = null;
        _dailyLimitOn  = false;
        _activeHoursOn = false;
        _appliesTo     = 'all';
      });
      _showBanner('Schedule removed');
    }
  }

  String? _bannerMsg;
  bool    _bannerIsError = false;

  void _showBanner(String msg, {bool isError = false}) {
    setState(() { _bannerMsg = msg; _bannerIsError = isError; });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _bannerMsg = null);
    });
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kPurple, strokeWidth: 2.5))
          : Stack(
              children: [
                CustomScrollView(
                  slivers: [
                    _buildHeader(),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          if (_bannerMsg != null) ...[
                            _Banner(msg: _bannerMsg!, isError: _bannerIsError),
                            const SizedBox(height: 16),
                          ],
                          if (_device == null) ...[
                            _NoDeviceCard(),
                          ] else ...[
                            _buildDailyLimitCard(),
                            const SizedBox(height: 16),
                            _buildActiveHoursCard(),
                            const SizedBox(height: 16),
                            _buildAppliesToCard(),
                            const SizedBox(height: 32),
                            if (_schedule != null) _buildClearButton(),
                          ],
                        ]),
                      ),
                    ),
                  ],
                ),
                // Pinned Save button
                if (_device != null)
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(context).padding.bottom + 20,
                    child: _SaveButton(saving: _saving, onTap: _save),
                  ),
              ],
            ),
    );
  }

  // ── header ────────────────────────────────────────────────────────────────

  SliverToBoxAdapter _buildHeader() {
    final hasSchedule = _schedule != null;
    final parts       = <String>[];
    if (_schedule?.hasDailyLimit == true)  parts.add(_fmtMinutes(_schedule!.dailyMinutes!));
    if (_schedule?.hasActiveHours == true) {
      parts.add('${_fmtHour(_schedule!.allowedStartHour!)}–${_fmtHour(_schedule!.allowedEndHour!)}');
    }
    final summary = parts.isEmpty ? 'No limits set' : parts.join(' · ');

    return SliverToBoxAdapter(
      child: Stack(
        children: [
          Container(
            height: 200,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          // Decorative blobs
          Positioned(
            top: -40,
            right: -30,
            child: _Blob(size: 160, opacity: 0.08),
          ),
          Positioned(
            bottom: 10,
            left: -20,
            child: _Blob(size: 100, opacity: 0.06),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back + title row
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(28),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded,
                              size: 16, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Text(
                        'Screen Time',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Status pill + summary
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: hasSchedule
                              ? _kGreen.withAlpha(50)
                              : Colors.white.withAlpha(25),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: hasSchedule
                                  ? _kGreen.withAlpha(120)
                                  : Colors.white.withAlpha(60)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: hasSchedule ? _kGreen : Colors.white.withAlpha(160),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              hasSchedule ? 'Active' : 'No schedule',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: hasSchedule ? _kGreen : Colors.white.withAlpha(180),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasSchedule) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            summary,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withAlpha(210),
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── daily limit card ──────────────────────────────────────────────────────

  Widget _buildDailyLimitCard() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toggle header
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _kOrange.withAlpha(25),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.timer_outlined, color: _kOrange, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Screen Time',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _kDark,
                      ),
                    ),
                    Text(
                      'Total time allowed per day',
                      style: TextStyle(fontSize: 12, color: _kMuted),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _dailyLimitOn,
                onChanged: (v) => setState(() => _dailyLimitOn = v),
                activeTrackColor: _kPurple,
              ),
            ],
          ),
          // Controls
          if (_dailyLimitOn) ...[
            const SizedBox(height: 20),
            // Big display
            Center(
              child: Text(
                _fmtMinutes(_dailyMinutes),
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w900,
                  color: _kDark,
                  letterSpacing: -2,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Center(
              child: Text(
                'per day',
                style: TextStyle(fontSize: 13, color: _kMuted),
              ),
            ),
            const SizedBox(height: 16),
            // Preset chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _kTimePresets.map((p) {
                  final selected = _dailyMinutes == p.minutes;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _dailyMinutes = p.minutes);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: selected ? _kPurple : const Color(0xFFEDE9FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          p.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : _kPurple,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── active hours card ─────────────────────────────────────────────────────

  Widget _buildActiveHoursCard() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _kPurple.withAlpha(22),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.schedule_rounded, color: _kPurple, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Hours',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _kDark,
                      ),
                    ),
                    Text(
                      'Device locked outside this window',
                      style: TextStyle(fontSize: 12, color: _kMuted),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _activeHoursOn,
                onChanged: (v) => setState(() => _activeHoursOn = v),
                activeTrackColor: _kPurple,
              ),
            ],
          ),
          if (_activeHoursOn) ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _HourStepper(
                    label: 'From',
                    hour: _startHour,
                    min: 0,
                    max: _endHour - 1,
                    onChanged: (h) => setState(() => _startHour = h),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        width: 28,
                        height: 2,
                        decoration: BoxDecoration(
                          color: _kMuted.withAlpha(80),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _HourStepper(
                    label: 'To',
                    hour: _endHour,
                    min: _startHour + 1,
                    max: 24,
                    onChanged: (h) => setState(() => _endHour = h),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _TimelineBar(startHour: _startHour, endHour: _endHour),
          ],
        ],
      ),
    );
  }

  // ── applies-to card ───────────────────────────────────────────────────────

  Widget _buildAppliesToCard() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Applies to',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _kDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Which days should this schedule be active?',
            style: TextStyle(fontSize: 12, color: _kMuted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _DayChip(
                label: 'All days',
                icon: Icons.calendar_month_rounded,
                selected: _appliesTo == 'all',
                onTap: () => setState(() => _appliesTo = 'all'),
              ),
              const SizedBox(width: 8),
              _DayChip(
                label: 'Weekdays',
                icon: Icons.work_outline_rounded,
                selected: _appliesTo == 'weekdays',
                onTap: () => setState(() => _appliesTo = 'weekdays'),
              ),
              const SizedBox(width: 8),
              _DayChip(
                label: 'Weekends',
                icon: Icons.weekend_outlined,
                selected: _appliesTo == 'weekends',
                onTap: () => setState(() => _appliesTo = 'weekends'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClearButton() {
    return Center(
      child: GestureDetector(
        onTap: _clearSchedule,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Remove schedule',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFFE63946),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x08000000), blurRadius: 16, offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: child,
      );
}

class _HourStepper extends StatelessWidget {
  final String label;
  final int    hour;
  final int    min;
  final int    max;
  final ValueChanged<int> onChanged;

  const _HourStepper({
    required this.label,
    required this.hour,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _kMuted,
                letterSpacing: 0.5)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFEDE9FF),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            children: [
              // Up button
              GestureDetector(
                onTap: hour < max
                    ? () {
                        HapticFeedback.selectionClick();
                        onChanged(hour + 1);
                      }
                    : null,
                child: Icon(Icons.keyboard_arrow_up_rounded,
                    size: 22,
                    color: hour < max ? _kPurple : _kMuted.withAlpha(80)),
              ),
              const SizedBox(height: 4),
              Text(
                _fmtHour(hour),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _kDark,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              // Down button
              GestureDetector(
                onTap: hour > min
                    ? () {
                        HapticFeedback.selectionClick();
                        onChanged(hour - 1);
                      }
                    : null,
                child: Icon(Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: hour > min ? _kPurple : _kMuted.withAlpha(80)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimelineBar extends StatelessWidget {
  final int startHour;
  final int endHour;

  const _TimelineBar({required this.startHour, required this.endHour});

  @override
  Widget build(BuildContext context) {
    final startFrac = startHour / 24.0;
    final endFrac   = endHour   / 24.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LayoutBuilder(
            builder: (ctx, c) => Stack(
              children: [
                // Background (blocked hours)
                Container(
                  height: 10,
                  width: c.maxWidth,
                  color: const Color(0xFFE63946).withAlpha(30),
                ),
                // Active window
                Positioned(
                  left: c.maxWidth * startFrac,
                  width: c.maxWidth * (endFrac - startFrac),
                  top: 0,
                  bottom: 0,
                  child: Container(color: _kGreen.withAlpha(180)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('12 AM', style: TextStyle(fontSize: 10, color: _kMuted)),
            Text('6 AM',  style: TextStyle(fontSize: 10, color: _kMuted)),
            Text('12 PM', style: TextStyle(fontSize: 10, color: _kMuted)),
            Text('6 PM',  style: TextStyle(fontSize: 10, color: _kMuted)),
            Text('12 AM', style: TextStyle(fontSize: 10, color: _kMuted)),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Container(width: 8, height: 8,
                decoration: BoxDecoration(color: _kGreen.withAlpha(180), shape: BoxShape.circle)),
            const SizedBox(width: 5),
            const Text('Allowed', style: TextStyle(fontSize: 11, color: _kMuted)),
            const SizedBox(width: 14),
            Container(width: 8, height: 8,
                decoration: BoxDecoration(
                    color: const Color(0xFFE63946).withAlpha(80), shape: BoxShape.circle)),
            const SizedBox(width: 5),
            const Text('Blocked', style: TextStyle(fontSize: 11, color: _kMuted)),
          ],
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  final String   label;
  final IconData icon;
  final bool     selected;
  final VoidCallback onTap;

  const _DayChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? _kPurple : const Color(0xFFF3F0FF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: selected ? Colors.white : _kPurple),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : _kPurple,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  final bool saving;
  final VoidCallback onTap;

  const _SaveButton({required this.saving, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: saving ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: saving
                ? [_kMuted.withAlpha(120), _kMuted.withAlpha(80)]
                : const [Color(0xFF8B6FF8), Color(0xFF5840D4)],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: saving
              ? []
              : [
                  BoxShadow(
                    color: _kPurple.withAlpha(70),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Center(
          child: saving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white))
              : const Text(
                  'Save Schedule',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String msg;
  final bool   isError;

  const _Banner({required this.msg, required this.isError});

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFFE63946) : _kGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDeviceCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        children: [
          Icon(Icons.devices_outlined, size: 40, color: _kMuted),
          SizedBox(height: 12),
          Text('No device linked',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: _kDark)),
          SizedBox(height: 6),
          Text(
            'Link a child device first to set a schedule',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _kMuted),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final double opacity;

  const _Blob({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: opacity),
        ),
      );
}
