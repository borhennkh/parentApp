import 'package:flutter/material.dart';

// A single box that pulses between two gray tones.
// Shape-matches the real content so the user knows what's loading.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Color?> _color;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
    _color = ColorTween(
      begin: const Color(0xFFEBE9F5),
      end:   const Color(0xFFF6F5FC),
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: _color.value,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

// ── Pre-built skeleton layouts ─────────────────────────────────────────────────

// Home screen dashboard skeleton
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero card
          const SkeletonBox(height: 150, radius: 24),
          const SizedBox(height: 14),
          // Weekly sparkline
          const SkeletonBox(height: 88, radius: 20),
          const SizedBox(height: 14),
          // Quick stats row
          Row(children: const [
            Expanded(child: SkeletonBox(height: 80, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 80, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 80, radius: 16)),
          ]),
          const SizedBox(height: 14),
          // Insight strip
          const SkeletonBox(height: 60, radius: 16),
          const SizedBox(height: 14),
          // Story card
          const SkeletonBox(height: 140, radius: 20),
          const SizedBox(height: 14),
          // Top apps card
          const SkeletonBox(height: 160, radius: 20),
        ],
      ),
    );
  }
}

// Activity / device-usage screen skeleton
class UsageSkeleton extends StatelessWidget {
  const UsageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compare row
          Row(children: const [
            Expanded(child: SkeletonBox(height: 72, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 72, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 72, radius: 16)),
          ]),
          const SizedBox(height: 20),
          // Hourly chart
          const SkeletonBox(height: 148, radius: 20),
          const SizedBox(height: 20),
          // Weekly bars
          const SkeletonBox(height: 120, radius: 20),
          const SizedBox(height: 20),
          // Category pill bar
          const SkeletonBox(height: 90, radius: 20),
          const SizedBox(height: 20),
          // Top apps
          const SkeletonBox(height: 220, radius: 20),
        ],
      ),
    );
  }
}

// Controls / app-usage screen skeleton
class ControlsSkeleton extends StatelessWidget {
  const ControlsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      itemCount: 8,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => Row(
        children: [
          // App icon placeholder
          const SkeletonBox(width: 44, height: 44, radius: 12),
          const SizedBox(width: 12),
          // Name + bar
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBox(height: 13, radius: 6),
                SizedBox(height: 7),
                SkeletonBox(height: 8, radius: 4),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Time placeholder
          const SkeletonBox(width: 38, height: 13, radius: 6),
        ],
      ),
    );
  }
}
