// Shared design tokens for the parent-app bonding + psychiatrist screens.
//
// Aligns with the existing moral_dashboard / monitoring screen palette
// (_kPurple / _kDark / _kMuted / _kBg) so the new Bond stack feels like a
// first-class member of the modern parent UI rather than a generic Material
// import.

import 'package:flutter/material.dart';

class BondPal {
  BondPal._();

  static const purple    = Color(0xFF7A5AF8);
  static const purpleDk  = Color(0xFF5B3FE0);
  static const dark      = Color(0xFF2D1B69);
  static const muted     = Color(0xFF9893B4);
  static const bg        = Color(0xFFF6F5FA);
  static const card      = Colors.white;
  static const border    = Color(0xFFE8E6F0);
  static const purpleFaint = Color(0xFFEDE9FF);

  static const amber     = Color(0xFFED8936);
  static const teal      = Color(0xFF14B8A6);
  static const pink      = Color(0xFFEC4899);
  static const success   = Color(0xFF14B881);
  static const warning   = Color(0xFFFF9F1C);
  static const danger    = Color(0xFFEF4444);

  static const starGold  = Color(0xFFFFB800);
  static const gemBlue   = Color(0xFF3B82F6);

  static const purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7A5AF8), Color(0xFF5B3FE0)],
  );

  static const purpleDeepGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6D4FF1), Color(0xFF3E2BAC)],
  );

  static const tealGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF14B8A6), Color(0xFF0D9488)],
  );
}

/// Hero header — gradient banner with title, optional subtitle, and a
/// chrome-free back button. Pass `bottom` to inject a stat strip or
/// progress bar in the lower half.
class BondHero extends StatelessWidget {
  const BondHero({
    super.key,
    required this.title,
    this.subtitle,
    this.emoji,
    this.gradient = BondPal.purpleGradient,
    this.trailing,
    this.bottom,
    this.height = 200,
    this.showBack = true,
  });

  final String title;
  final String? subtitle;
  final String? emoji;
  final LinearGradient gradient;
  final Widget? trailing;
  final Widget? bottom;
  final double height;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
            ),
          ),
          Positioned(top: -36, right: -24, child: _blob(110, .10)),
          Positioned(bottom: 24, left: -20, child: _blob(70, .07)),
          Padding(
            padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 6,
                left: 16,
                right: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (showBack) _CircleBtn(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const Spacer(),
                  if (trailing != null) trailing!,
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  if (emoji != null) ...[
                    Text(emoji!, style: const TextStyle(fontSize: 30)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.1,
                            )),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(subtitle!,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withOpacity(0.85),
                                fontWeight: FontWeight.w500,
                              )),
                        ],
                      ],
                    ),
                  ),
                ]),
                if (bottom != null) ...[
                  const Spacer(),
                  bottom!,
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(alpha),
          shape: BoxShape.circle,
        ),
      );
}

class _CircleBtn extends StatelessWidget {
  const _CircleBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withOpacity(0.22),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ),
      );
}

/// Hero stat tile — used in the "stat strip" floating over the bottom of a
/// hero gradient (matches the moral_dashboard pattern).
class BondHeroStat extends StatelessWidget {
  const BondHeroStat({super.key, required this.value, required this.label, this.icon});
  final String value;
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: Colors.white.withOpacity(0.85), size: 14),
          const SizedBox(height: 2),
        ],
        Text(value,
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.0)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: Colors.white.withOpacity(0.85),
                fontWeight: FontWeight.w500)),
      ],
    );
  }
}

/// Rounded white card with soft purple shadow — the standard content tile.
class BondCard extends StatelessWidget {
  const BondCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: BondPal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BondPal.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: BondPal.purple.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Section title used between cards on long scrollable screens.
class BondSectionTitle extends StatelessWidget {
  const BondSectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Row(
        children: [
          Text(text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: BondPal.dark,
                letterSpacing: 0.2,
              )),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Reusable shimmer-style skeleton that pulses opacity. No package
/// dependency.
class BondSkeleton extends StatefulWidget {
  const BondSkeleton({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 8,
  });
  final double height;
  final double width;
  final double radius;
  @override
  State<BondSkeleton> createState() => _BondSkeletonState();
}

class _BondSkeletonState extends State<BondSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = (_ctrl.value * 0.5) + 0.25;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: BondPal.purple.withOpacity(t * 0.15),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Centered empty-state placeholder with optional CTA.
class BondEmptyState extends StatelessWidget {
  const BondEmptyState({
    super.key,
    required this.emoji,
    required this.title,
    this.hint,
    this.ctaLabel,
    this.onCta,
  });
  final String emoji;
  final String title;
  final String? hint;
  final String? ctaLabel;
  final VoidCallback? onCta;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84, height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BondPal.purple.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 44)),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: BondPal.dark,
                )),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: BondPal.muted)),
            ],
            if (ctaLabel != null && onCta != null) ...[
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: onCta,
                style: ElevatedButton.styleFrom(
                  backgroundColor: BondPal.purple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(ctaLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
