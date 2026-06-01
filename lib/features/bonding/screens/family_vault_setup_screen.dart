// Parent: set up or reconfigure the active Family Vault.
//
// Pink-gradient hero (vault theme), then reward presets, free-text reward
// + description, animated BondToken target slider, save CTA. Matches the
// BondPal design language used across the new bonding screens.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bonding_api.dart';
import '../widgets/bond_design.dart';

class FamilyVaultSetupScreen extends StatefulWidget {
  const FamilyVaultSetupScreen({
    super.key,
    required this.pairingId,
    this.initialReward,
    this.initialDescription,
    this.initialTarget,
  });
  final String pairingId;
  final String? initialReward;
  final String? initialDescription;
  final int? initialTarget;

  @override
  State<FamilyVaultSetupScreen> createState() => _FamilyVaultSetupScreenState();
}

class _FamilyVaultSetupScreenState extends State<FamilyVaultSetupScreen> {
  final _api = BondingApi();
  final _rewardCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  int _target = 50;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rewardCtrl.text = widget.initialReward ?? '';
    _descCtrl.text = widget.initialDescription ?? '';
    _target = widget.initialTarget ?? 50;
  }

  static const _presets = [
    ('🎬', 'Movie night together', 30),
    ('🌳', 'Park day', 40),
    ('🍰', 'Special dessert', 25),
    ('📚', 'New book of their choice', 60),
    ('🎢', 'Trip to the zoo', 100),
    ('🍕', 'Pizza dinner', 35),
  ];

  @override
  void dispose() {
    _rewardCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rewardCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Pick or type a reward first.'),
        backgroundColor: BondPal.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ));
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    final ok = await _api.configureVault(
      pairingId: widget.pairingId,
      description: _descCtrl.text.trim(),
      target: _target,
      reward: _rewardCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok != null) Navigator.of(context).pop(ok);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BondPal.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: BondHero(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEC4899), Color(0xFFDB2777)],
              ),
              title: 'Family Vault',
              subtitle: 'Set a real-world goal you build toward together',
              emoji: '🏆',
              height: 200,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const BondSectionTitle('PICK A REWARD'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presets.map((p) {
                    final selected = _rewardCtrl.text == p.$2;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _rewardCtrl.text = p.$2;
                          _target = p.$3;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? const LinearGradient(
                                  colors: [Color(0xFFEC4899), Color(0xFFDB2777)],
                                )
                              : null,
                          color: selected ? null : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? BondPal.pink.withOpacity(0.65)
                                : BondPal.border,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: BondPal.pink.withOpacity(0.30),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(p.$1,
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 6),
                          Text(p.$2,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : BondPal.dark)),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white.withOpacity(0.25)
                                  : BondPal.pink.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('${p.$3}❤️',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: selected
                                        ? Colors.white
                                        : BondPal.pink)),
                          ),
                        ]),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                const BondSectionTitle('CUSTOMISE'),
                BondCard(
                  child: Column(children: [
                    TextField(
                      controller: _rewardCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Reward',
                        labelStyle: const TextStyle(color: BondPal.muted),
                        hintText: 'Trip to the zoo, ice cream sunday…',
                        filled: true,
                        fillColor: BondPal.bg,
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: BondPal.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: BondPal.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                              color: BondPal.pink.withOpacity(0.55), width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Description (optional)',
                        labelStyle: const TextStyle(color: BondPal.muted),
                        hintText: 'A note about why this matters to you both',
                        filled: true,
                        fillColor: BondPal.bg,
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: BondPal.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: BondPal.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                              color: BondPal.pink.withOpacity(0.55), width: 1.5),
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                const BondSectionTitle('BONDTOKEN TARGET'),
                BondCard(
                  child: Column(children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('❤️', style: TextStyle(fontSize: 26)),
                        const SizedBox(width: 8),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 10, end: _target.toDouble()),
                          duration: const Duration(milliseconds: 240),
                          builder: (_, v, __) => Text(
                            v.round().toString(),
                            style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                color: BondPal.pink),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text('tokens',
                            style: TextStyle(
                                fontSize: 14,
                                color: BondPal.muted,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: BondPal.pink,
                        inactiveTrackColor: BondPal.pink.withOpacity(0.18),
                        thumbColor: BondPal.pink,
                        overlayColor: BondPal.pink.withOpacity(0.18),
                        valueIndicatorColor: BondPal.pink,
                      ),
                      child: Slider(
                        value: _target.toDouble(),
                        min: 10,
                        max: 150,
                        divisions: 14,
                        label: '$_target',
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          setState(() => _target = v.round());
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('Quick win • 10',
                            style:
                                TextStyle(fontSize: 11, color: BondPal.muted)),
                        Text('Big goal • 150',
                            style:
                                TextStyle(fontSize: 11, color: BondPal.muted)),
                      ],
                    ),
                  ]),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(_saving ? 'Saving…' : 'Save vault',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BondPal.pink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
