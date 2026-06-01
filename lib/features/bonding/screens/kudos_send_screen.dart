// Parent: send a Kudos to the kid (sticker / preset animation / optional note).
//
// Pink-gradient hero (kudos = affection theme), sticker grid with selected
// state animation, optional note, two send CTAs.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bonding_api.dart';
import '../widgets/bond_design.dart';

class KudosSendScreen extends StatefulWidget {
  const KudosSendScreen({
    super.key,
    required this.pairingId,
    required this.parentId,
    required this.childId,
  });
  final String pairingId, parentId, childId;

  @override
  State<KudosSendScreen> createState() => _KudosSendScreenState();
}

class _KudosSendScreenState extends State<KudosSendScreen> {
  final _api = BondingApi();
  final _msg = TextEditingController();
  String _selectedPreset = 'thumbs_up';
  bool _sending = false;
  String? _statusMsg;
  bool _statusOk = true;

  static const _stickers = [
    ('thumbs_up', '👍', 'Great job'),
    ('high_five', '🙌', 'High five'),
    ('heart',     '❤️', 'Love you'),
    ('star',      '⭐', 'Star kid'),
    ('hug',       '🤗', 'Big hug'),
    ('strong',    '💪', 'So strong'),
  ];

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send(String type) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _sending = true;
      _statusMsg = null;
    });
    final ok = await _api.sendKudos(
      pairingId: widget.pairingId,
      senderId: widget.parentId,
      recipientId: widget.childId,
      type: type,
      presetKey: type == 'STICKER' ? _selectedPreset : null,
      message: _msg.text.trim().isEmpty ? null : _msg.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _statusOk = ok;
      _statusMsg = ok ? "Sent! Your kid's inbox just lit up ✨" : 'Could not send. Try again.';
    });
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
              title: 'Send Kudos',
              subtitle: 'A tiny token of love your kid can read anytime',
              emoji: '💕',
              height: 190,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const BondSectionTitle('PICK A STICKER'),
                BondCard(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _stickers.map((s) {
                      final selected = _selectedPreset == s.$1;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedPreset = s.$1);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 92,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? const LinearGradient(
                                    colors: [Color(0xFFFCE7F3), Color(0xFFFBCFE8)],
                                  )
                                : null,
                            color: selected ? null : BondPal.bg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? BondPal.pink.withOpacity(0.55)
                                  : BondPal.border,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Column(children: [
                            Text(s.$2, style: const TextStyle(fontSize: 30)),
                            const SizedBox(height: 4),
                            Text(
                              s.$3,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: selected ? BondPal.pink : BondPal.muted,
                              ),
                            ),
                          ]),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 18),
                const BondSectionTitle('ADD A NOTE  (optional)'),
                BondCard(
                  child: TextField(
                    controller: _msg,
                    maxLines: 2,
                    maxLength: 100,
                    decoration: InputDecoration(
                      hintText: 'e.g. "I noticed how patient you were today"',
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
                            color: BondPal.pink.withOpacity(0.55), width: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _sending ? null : () => _send('STICKER'),
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded),
                    label: const Text('Send sticker',
                        style: TextStyle(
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
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed:
                        _sending ? null : () => _send('PRESET_ANIMATION'),
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('Send animated kudos',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BondPal.pink,
                      side: BorderSide(color: BondPal.pink.withOpacity(0.55)),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: (_statusOk ? BondPal.success : BondPal.danger)
                          .withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: (_statusOk ? BondPal.success : BondPal.danger)
                              .withOpacity(0.40)),
                    ),
                    child: Row(children: [
                      Icon(
                        _statusOk
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        color: _statusOk ? BondPal.success : BondPal.danger,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_statusMsg!,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _statusOk
                                    ? BondPal.success
                                    : BondPal.danger,
                                fontSize: 13)),
                      ),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
