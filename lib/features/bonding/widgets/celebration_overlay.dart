// Full-screen celebration overlay for parent-side milestones (vault complete,
// first kudos sent, etc.). Mirrors the child-app version with the parent
// palette (BondPal) so visuals stay consistent.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bond_design.dart';

Future<void> showCelebration(
  BuildContext context, {
  required String emoji,
  required String title,
  String? subtitle,
  Duration duration = const Duration(seconds: 3),
}) async {
  HapticFeedback.heavyImpact();
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Celebration',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => _Celebration(
      emoji: emoji,
      title: title,
      subtitle: subtitle,
      autoDismissAfter: duration,
    ),
    transitionBuilder: (_, anim, __, child) =>
        FadeTransition(opacity: anim, child: child),
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration({
    required this.emoji,
    required this.title,
    this.subtitle,
    required this.autoDismissAfter,
  });
  final String emoji;
  final String title;
  final String? subtitle;
  final Duration autoDismissAfter;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration>
    with TickerProviderStateMixin {
  late final AnimationController _scaleCtrl;
  late final AnimationController _confettiCtrl;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();
    Future.delayed(widget.autoDismissAfter, () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    _confettiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _confettiCtrl,
              builder: (_, __) => CustomPaint(
                painter: _ConfettiPainter(progress: _confettiCtrl.value),
              ),
            ),
          ),
          Center(
            child: ScaleTransition(
              scale: CurvedAnimation(
                  parent: _scaleCtrl, curve: Curves.elasticOut),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.symmetric(
                    vertical: 32, horizontal: 28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.20),
                      blurRadius: 40,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.emoji,
                        style: const TextStyle(fontSize: 88)),
                    const SizedBox(height: 14),
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: BondPal.dark,
                      ),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.subtitle!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: BondPal.muted,
                          height: 1.3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text('Tap to dismiss',
                        style: TextStyle(
                            fontSize: 11,
                            color: BondPal.muted.withOpacity(0.7))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress})
      : pieces = List.generate(60, (i) => _ConfettiPiece(i));
  final double progress;
  final List<_ConfettiPiece> pieces;

  static const _palette = [
    BondPal.amber,
    BondPal.pink,
    BondPal.purple,
    BondPal.teal,
    BondPal.starGold,
    BondPal.gemBlue,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final t = (progress + p.delay).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final opacity = (1 - ((t - 0.7).clamp(0.0, 0.3) / 0.3)).clamp(0.0, 1.0);

      final x = p.xStart * size.width + (math.sin(t * math.pi * 2) * p.drift);
      final y = -20 + t * (size.height + 40);
      final angle = t * p.spin * math.pi * 2;
      paint.color =
          _palette[p.colourIdx % _palette.length].withOpacity(opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 8, height: 12),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) =>
      old.progress != progress;
}

class _ConfettiPiece {
  _ConfettiPiece(int i)
      : xStart = (_rand.nextDouble() * 0.9 + 0.05),
        delay = -(_rand.nextDouble() * 0.4),
        drift = _rand.nextDouble() * 80 - 40,
        spin = _rand.nextDouble() * 2 - 1,
        colourIdx = _rand.nextInt(6);
  final double xStart;
  final double delay;
  final double drift;
  final double spin;
  final int colourIdx;
  static final _rand = math.Random();
}
