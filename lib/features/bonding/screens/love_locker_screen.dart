// Love Locker — unified timeline of surprise gifts + co-adventures.
//
// Purple-gradient hero (memory/keepsake theme), single chronological list
// with icon-coded entries (gift / adventure) and status chips.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';

class LoveLockerScreen extends StatefulWidget {
  const LoveLockerScreen({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<LoveLockerScreen> createState() => _LoveLockerScreenState();
}

class _LoveLockerScreenState extends State<LoveLockerScreen> {
  final _api = BondingApi();
  List<dynamic> _timeline = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      _api.giftHistory(widget.pairingId),
      _api.coAdventuresLog(widget.pairingId),
    ]);
    if (!mounted) return;
    final gifts = results[0] as List<SurpriseGift>;
    final advs = results[1] as List<CoAdventure>;
    final merged = <dynamic>[...gifts, ...advs];
    merged.sort((a, b) {
      final da = a is SurpriseGift ? a.createdAt : DateTime.now();
      final db = b is SurpriseGift ? b.createdAt : DateTime.now();
      return db.compareTo(da);
    });
    setState(() {
      _timeline = merged;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BondPal.bg,
      body: RefreshIndicator(
        color: BondPal.purple,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: BondHero(
                gradient: BondPal.purpleGradient,
                title: 'Love Locker',
                subtitle: 'Every kindness you and your kid have shared',
                emoji: '💝',
                height: 190,
                trailing: Material(
                  color: Colors.white.withOpacity(0.22),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _load,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.refresh_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, __) => const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: BondCard(
                        child: BondSkeleton(width: double.infinity, height: 40),
                      ),
                    ),
                    childCount: 4,
                  ),
                ),
              )
            else if (_timeline.isEmpty)
              const SliverFillRemaining(
                child: BondEmptyState(
                  emoji: '💝',
                  title: 'Your locker is empty',
                  hint:
                      "Send a surprise gift or co-adventure with your kid — every shared moment lives here forever.",
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) {
                      final item = _timeline[i];
                      if (item is SurpriseGift) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _GiftRow(g: item),
                        );
                      } else if (item is CoAdventure) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _AdventureRow(a: item),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                    childCount: _timeline.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GiftRow extends StatelessWidget {
  const _GiftRow({required this.g});
  final SurpriseGift g;
  @override
  Widget build(BuildContext context) {
    final seen = g.status == 'SEEN';
    final color = seen ? BondPal.success : BondPal.amber;
    return BondCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.amber.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.card_giftcard_rounded,
              color: BondPal.amber, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Surprise gift • +${g.stars}⭐',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              if (g.voiceNote.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(g.voiceNote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        color: BondPal.muted,
                        fontStyle: FontStyle.italic)),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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

class _AdventureRow extends StatelessWidget {
  const _AdventureRow({required this.a});
  final CoAdventure a;
  @override
  Widget build(BuildContext context) {
    final verified = a.status == 'VERIFIED';
    final color = verified ? BondPal.success : BondPal.teal;
    return BondCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              Text('${a.rewardStars}⭐ • ${a.rewardGems}💎',
                  style: const TextStyle(
                      fontSize: 11, color: BondPal.muted)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(a.status,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ),
      ]),
    );
  }
}
