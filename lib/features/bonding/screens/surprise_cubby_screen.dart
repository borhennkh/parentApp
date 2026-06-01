// Parent: send a Surprise gift (Stars + note) — limited to 1 / 24h, max 25⭐.
//
// Amber gradient hero (cubby = warm/surprise theme), animated star slider
// with live preview tile, note field, send CTA, history list with status
// badges.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';

class SurpriseCubbyScreen extends StatefulWidget {
  const SurpriseCubbyScreen({
    super.key,
    required this.pairingId,
    required this.parentId,
    required this.childId,
  });
  final String pairingId, parentId, childId;

  @override
  State<SurpriseCubbyScreen> createState() => _SurpriseCubbyScreenState();
}

class _SurpriseCubbyScreenState extends State<SurpriseCubbyScreen> {
  final _api = BondingApi();
  final _note = TextEditingController();
  int _stars = 10;
  bool _sending = false;
  String? _flash;
  bool _flashOk = true;
  List<SurpriseGift> _history = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await _api.giftHistory(widget.pairingId);
    if (!mounted) return;
    setState(() => _history = h);
  }

  Future<void> _send() async {
    HapticFeedback.mediumImpact();
    setState(() => _sending = true);
    final ok = await _api.sendSurprise(
      pairingId: widget.pairingId,
      parentId: widget.parentId,
      childId: widget.childId,
      stars: _stars,
      voiceNote: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _flashOk = ok;
      _flash = ok
          ? 'Surprise sent! Your kid will see a reveal next time they open the app ✨'
          : 'Hold on — 1 gift per 24h, max 25 stars per gift.';
    });
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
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
                colors: [Color(0xFFED8936), Color(0xFFDD6B20)],
              ),
              title: 'Surprise Cubby',
              subtitle: 'A burst of stars + a tiny note. Once a day, max 25⭐',
              emoji: '🎁',
              height: 200,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const BondSectionTitle('SEND A SURPRISE'),
                BondCard(
                  child: Column(children: [
                    // Live preview of what the kid will get
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFF5CF), Color(0xFFFFE5B4)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: BondPal.amber.withOpacity(0.35)),
                      ),
                      child: Row(children: [
                        Container(
                          width: 56, height: 56,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFED8936), Color(0xFFDD6B20)],
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.card_giftcard_rounded,
                              color: Colors.white, size: 30),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('A surprise from your grown-up',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: BondPal.muted,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(
                                      begin: 1, end: _stars.toDouble()),
                                  duration:
                                      const Duration(milliseconds: 240),
                                  builder: (_, v, __) => Text(
                                    '+${v.round()}',
                                    style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFDD6B20)),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text('⭐',
                                    style: TextStyle(fontSize: 22)),
                              ],
                            ),
                          ],
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    // Star slider
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: BondPal.amber,
                        inactiveTrackColor:
                            BondPal.amber.withOpacity(0.18),
                        thumbColor: BondPal.amber,
                        overlayColor: BondPal.amber.withOpacity(0.18),
                        valueIndicatorColor: BondPal.amber,
                      ),
                      child: Slider(
                        value: _stars.toDouble(),
                        min: 1,
                        max: 25,
                        divisions: 24,
                        label: '$_stars',
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          setState(() => _stars = v.round());
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('Tiny lift • 1',
                            style:
                                TextStyle(fontSize: 11, color: BondPal.muted)),
                        Text('Big boost • 25',
                            style:
                                TextStyle(fontSize: 11, color: BondPal.muted)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _note,
                      maxLength: 120,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Add a note (e.g. "Proud of you today")',
                        hintStyle:
                            const TextStyle(color: BondPal.muted, fontSize: 13),
                        filled: true,
                        fillColor: BondPal.bg,
                        contentPadding: const EdgeInsets.all(14),
                        counterStyle:
                            const TextStyle(color: BondPal.muted, fontSize: 11),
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
                              color: BondPal.amber.withOpacity(0.55),
                              width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(_sending ? 'Sending…' : 'Send gift',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BondPal.amber,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                      ),
                    ),
                    if (_flash != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color:
                              (_flashOk ? BondPal.success : BondPal.danger)
                                  .withOpacity(0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: (_flashOk
                                      ? BondPal.success
                                      : BondPal.danger)
                                  .withOpacity(0.40)),
                        ),
                        child: Row(children: [
                          Icon(
                              _flashOk
                                  ? Icons.check_circle_rounded
                                  : Icons.error_outline_rounded,
                              color: _flashOk
                                  ? BondPal.success
                                  : BondPal.danger,
                              size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_flash!,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _flashOk
                                        ? BondPal.success
                                        : BondPal.danger)),
                          ),
                        ]),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 20),
                const BondSectionTitle('HISTORY'),
                if (_history.isEmpty)
                  BondCard(
                    child: Row(children: [
                      Container(
                        width: 36, height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: BondPal.amber.withOpacity(0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.history_rounded,
                            color: BondPal.amber, size: 18),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'No surprises yet — send your first one above!',
                          style: TextStyle(
                              fontSize: 13,
                              color: BondPal.muted,
                              height: 1.4),
                        ),
                      ),
                    ]),
                  )
                else
                  ..._history.map((g) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _GiftHistoryTile(g: g),
                      )),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _GiftHistoryTile extends StatelessWidget {
  const _GiftHistoryTile({required this.g});
  final SurpriseGift g;
  @override
  Widget build(BuildContext context) {
    final seen = g.status == 'SEEN';
    final color = seen ? BondPal.success : BondPal.amber;
    final dateStr =
        '${g.createdAt.year}-${g.createdAt.month.toString().padLeft(2, '0')}-'
        '${g.createdAt.day.toString().padLeft(2, '0')}';
    return BondCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.card_giftcard_rounded, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '+${g.stars} ⭐',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: BondPal.dark),
              ),
              const SizedBox(height: 2),
              Text(
                g.voiceNote.isEmpty ? dateStr : g.voiceNote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 12, color: BondPal.muted),
              ),
            ],
          ),
        ),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(seen ? 'Opened' : 'Waiting',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ),
      ]),
    );
  }
}
