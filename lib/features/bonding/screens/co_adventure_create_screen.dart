// Parent: create a Co-Adventure (joint quest with the kid) + verify any
// already done by the child.
//
// Teal-gradient hero (adventure/exploration theme), template chips,
// title+desc form, animated star/gem reward sliders, save CTA.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';

class CoAdventureCreateScreen extends StatefulWidget {
  const CoAdventureCreateScreen({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<CoAdventureCreateScreen> createState() =>
      _CoAdventureCreateScreenState();
}

class _CoAdventureCreateScreenState extends State<CoAdventureCreateScreen> {
  final _api = BondingApi();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  int _stars = 5;
  int _gems = 1;
  bool _saving = false;
  List<CoAdventure> _open = const [];

  static const _templates = [
    ('📚', 'Read a story together', 'Take turns reading a chapter at bedtime.'),
    ('🏃', 'Move together', '5 minutes of jumping jacks side-by-side.'),
    ('🎨', 'Art swap', 'Both draw something — swap and react.'),
    ('🍳', 'Cook a snack together', 'Pick a simple recipe and make it.'),
  ];

  @override
  void initState() {
    super.initState();
    _loadOpen();
  }

  Future<void> _loadOpen() async {
    final r = await _api.coAdventuresLog(widget.pairingId);
    if (!mounted) return;
    setState(() => _open = r
        .where((a) => a.status != 'VERIFIED' && a.status != 'EXPIRED')
        .toList());
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Give your adventure a title first.'),
        backgroundColor: BondPal.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ));
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    final adv = await _api.createCoAdventure(
      pairingId: widget.pairingId,
      title: _title.text.trim(),
      description: _desc.text.trim(),
      rewardStars: _stars,
      rewardGems: _gems,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (adv != null) Navigator.of(context).pop(adv);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BondPal.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: BondHero(
              gradient: BondPal.tealGradient,
              title: 'New Adventure',
              subtitle: 'A joint mission you and your kid both confirm',
              emoji: '🗺️',
              height: 200,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (_open.isNotEmpty) ...[
                  BondSectionTitle('AWAITING YOUR VERIFICATION',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: BondPal.amber,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('${_open.length}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      )),
                  ..._open.map((a) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _OpenAdventureCard(
                          a: a,
                          onVerify: () async {
                            HapticFeedback.mediumImpact();
                            await _api.verifyCoAdventure(a.id);
                            _loadOpen();
                          },
                        ),
                      )),
                  const SizedBox(height: 18),
                ],
                const BondSectionTitle('PICK A TEMPLATE'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _templates.map((t) {
                    final selected = _title.text == t.$2;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _title.text = t.$2;
                          _desc.text = t.$3;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          gradient: selected ? BondPal.tealGradient : null,
                          color: selected ? null : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? BondPal.teal.withOpacity(0.55)
                                : BondPal.border,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: BondPal.teal.withOpacity(0.25),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(t.$1,
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 6),
                          Text(t.$2,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : BondPal.dark)),
                        ]),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                const BondSectionTitle('DETAILS'),
                BondCard(
                  child: Column(children: [
                    TextField(
                      controller: _title,
                      onChanged: (_) => setState(() {}),
                      decoration: _inputDeco('Title', 'Read a story together'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _desc,
                      maxLines: 3,
                      decoration: _inputDeco('Description',
                          'How will you do it together?'),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                const BondSectionTitle('REWARD'),
                BondCard(
                  child: Column(children: [
                    _RewardSlider(
                      emoji: '⭐',
                      label: 'Stars',
                      value: _stars,
                      min: 1,
                      max: 10,
                      color: BondPal.starGold,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => _stars = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    _RewardSlider(
                      emoji: '💎',
                      label: 'Gems',
                      value: _gems,
                      min: 0,
                      max: 5,
                      color: BondPal.gemBlue,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => _gems = v);
                      },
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
                        : const Icon(Icons.explore_rounded),
                    label: Text(_saving ? 'Saving…' : 'Create adventure',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BondPal.teal,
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

  InputDecoration _inputDeco(String label, String hint) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: BondPal.muted),
        hintText: hint,
        hintStyle: const TextStyle(color: BondPal.muted, fontSize: 13),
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
          borderSide:
              BorderSide(color: BondPal.teal.withOpacity(0.55), width: 1.5),
        ),
      );
}

class _OpenAdventureCard extends StatelessWidget {
  const _OpenAdventureCard({required this.a, required this.onVerify});
  final CoAdventure a;
  final VoidCallback onVerify;
  @override
  Widget build(BuildContext context) {
    final childDone = a.status == 'CHILD_DONE';
    return BondCard(
      child: Row(children: [
        Container(
          width: 40, height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.teal.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.flag_rounded,
              color: BondPal.teal, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a.title,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              Text('${a.rewardStars}⭐ • ${a.rewardGems}💎',
                  style:
                      const TextStyle(fontSize: 11, color: BondPal.muted)),
            ],
          ),
        ),
        if (childDone)
          ElevatedButton(
            onPressed: onVerify,
            style: ElevatedButton.styleFrom(
              backgroundColor: BondPal.success,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: const Text('Verify',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700)),
          )
        else
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: BondPal.amber.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(a.status,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: BondPal.amber)),
          ),
      ]),
    );
  }
}

class _RewardSlider extends StatelessWidget {
  const _RewardSlider({
    required this.emoji,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });
  final String emoji;
  final String label;
  final int value;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(emoji, style: const TextStyle(fontSize: 22)),
      const SizedBox(width: 8),
      SizedBox(
        width: 60,
        child: Text(
          '$value $label',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: color),
        ),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            inactiveTrackColor: color.withOpacity(0.18),
            thumbColor: color,
            overlayColor: color.withOpacity(0.18),
            valueIndicatorColor: color,
          ),
          child: Slider(
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            label: '$value',
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ),
    ]);
  }
}
