// Bond Dashboard — parent's top-level family-bond view.
//
// Modern layout matching the moral_dashboard / monitoring screen aesthetic:
//   • Purple gradient hero with child level + name + emoji
//   • Floating stat strip (Stars / Gems / BondTokens) overlapping the hero
//   • Weekly summary card (Phase N data)
//   • Vault progress card
//   • Streak row with tier badges (Bronze/Silver/Gold/Diamond)
//   • Quick-actions grid: Kudos / Adventure / Cubby / Locker
//   • Action stack: Prize Shop / Custom Tasks / AI Wellbeing
//
// All actions push to existing feature screens; the new design only changes
// how the surface looks (no behavioural changes).

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';
import '../widgets/celebration_overlay.dart';
import '../../psychiatrist/screens/psychiatrist_screen.dart';
import 'co_adventure_create_screen.dart';
import 'custom_tasks_screen.dart';
import 'family_vault_setup_screen.dart';
import 'kudos_send_screen.dart';
import 'love_locker_screen.dart';
import 'prize_shop_screen.dart';
import 'surprise_cubby_screen.dart';
import 'weekly_summary_card.dart';

class BondDashboardScreen extends StatefulWidget {
  const BondDashboardScreen({
    super.key,
    required this.pairingId,
    required this.parentId,
    required this.childId,
  });
  final String pairingId;
  final String parentId;
  final String childId;

  @override
  State<BondDashboardScreen> createState() => _BondDashboardScreenState();
}

class _BondDashboardScreenState extends State<BondDashboardScreen> {
  final _api = BondingApi();
  FamilyVault? _vault;
  List<FamilyStreak> _streaks = const [];
  ChildLevelInfo _level = ChildLevelInfo.empty();
  int _stars = 0;
  int _gems = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // Lazy-init pairing on backend to avoid 403 BONDING_NOT_ENABLED on
    // the first write action.
    await _api.bondingConfig(
      widget.pairingId,
      parentId: widget.parentId,
      childId: widget.childId,
    );
    final results = await Future.wait<dynamic>([
      _api.vaultFor(widget.pairingId),
      _api.streaks(widget.pairingId),
      _api.wallet(widget.pairingId),
      _api.childLevel(widget.pairingId),
    ]);
    if (!mounted) return;
    // Detect vault transition to COMPLETE for the celebration overlay.
    final newVault = results[0] as FamilyVault?;
    final wasComplete = (_vault?.status == 'COMPLETE');
    final nowComplete = (newVault?.status == 'COMPLETE');
    final justCompletedVault = !_loading && !wasComplete && nowComplete;

    setState(() {
      _vault = newVault;
      _streaks = results[1] as List<FamilyStreak>;
      final sc = results[2] as Map<String, int>;
      _stars = sc['stars'] ?? 0;
      _gems = sc['gems'] ?? 0;
      _level = results[3] as ChildLevelInfo;
      _loading = false;
    });

    if (justCompletedVault) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showCelebration(
            context,
            emoji: '🏆',
            title: 'Vault complete!',
            subtitle:
                'Your family filled the BondTokens — time to celebrate the reward together!',
          );
        }
      });
    }
  }

  Future<T?> _push<T>(Widget w) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => w));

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
              child: _hero(),
            ),
            // Floating stat strip overlaps the hero by 36px.
            SliverToBoxAdapter(
              child: Transform.translate(
                offset: const Offset(0, -36),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _statStrip(),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Weekly summary
                  WeeklySummaryCard(pairingId: widget.pairingId),
                  const SizedBox(height: 16),
                  // Vault
                  _vaultCard(),
                  const SizedBox(height: 16),
                  // Streaks
                  _streakCard(),
                  const SizedBox(height: 18),
                  const BondSectionTitle('QUICK ACTIONS'),
                  _quickActions(),
                  const SizedBox(height: 18),
                  const BondSectionTitle('MANAGE'),
                  _actionButton(
                    icon: Icons.storefront_rounded,
                    label: 'Prize Shop & Requests',
                    color: BondPal.purple,
                    onTap: () => _push(PrizeShopScreen(pairingId: widget.pairingId))
                        .then((_) => _load()),
                    filled: true,
                  ),
                  const SizedBox(height: 10),
                  _actionButton(
                    icon: Icons.checklist_rtl_rounded,
                    label: 'Custom Tasks',
                    color: BondPal.purple,
                    onTap: () => _push(CustomTasksScreen(pairingId: widget.pairingId)),
                  ),
                  const SizedBox(height: 10),
                  _actionButton(
                    icon: Icons.psychology_outlined,
                    label: 'AI Wellbeing Report',
                    color: BondPal.teal,
                    onTap: () => _push(PsychiatristScreen(
                      parentId: widget.parentId,
                      childId: widget.childId,
                    )),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Hero with child level + emoji + score chip ────────────────────────────

  Widget _hero() {
    final unlocked = _level.unlocks;
    return BondHero(
      showBack: false,  // Bond is a tab, not a pushed route
      gradient: BondPal.purpleGradient,
      title: 'Family Bond',
      subtitle: _loading
          ? 'Loading…'
          : 'Level ${_level.level} — ${_level.title}',
      emoji: _level.emoji,
      trailing: Material(
        color: Colors.white.withOpacity(0.22),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _load,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
          ),
        ),
      ),
      height: 220,
      bottom: _level.starsToNextLevel > 0
          ? Padding(
              padding: const EdgeInsets.only(right: 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(
                      '${_level.starsIntoLevel} / ${_level.starsIntoLevel + _level.starsToNextLevel}⭐ to Lv ${_level.level + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withOpacity(0.85),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (unlocked.length >= 2) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.20),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${unlocked.length} unlocks',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: _level.starsIntoLevel /
                            (_level.starsIntoLevel + _level.starsToNextLevel)
                                .clamp(1, 9999),
                      ),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: Colors.white.withOpacity(0.22),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Widget _statStrip() {
    final tokens = _vault?.currentBondTokens ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: BondPal.purple.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(child: _statTile('⭐', _stars, 'Stars', BondPal.starGold)),
          _divider(),
          Expanded(child: _statTile('💎', _gems, 'Gems', BondPal.gemBlue)),
          _divider(),
          Expanded(child: _statTile('❤️', tokens, 'Tokens', BondPal.pink)),
        ],
      ),
    );
  }

  Widget _statTile(String emoji, int value, String label, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 4),
        Text('$value',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color)),
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                color: BondPal.muted,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 36,
        color: BondPal.border,
      );

  // ── Vault ─────────────────────────────────────────────────────────────────

  Widget _vaultCard() {
    final v = _vault;
    return BondCard(
      onTap: () => _push(FamilyVaultSetupScreen(pairingId: widget.pairingId))
          .then((_) => _load()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BondPal.pink.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Text('🏆', style: TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Family Vault',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: BondPal.dark)),
              ),
              const Icon(Icons.edit_rounded,
                  size: 16, color: BondPal.muted),
            ],
          ),
          const SizedBox(height: 12),
          if (v == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No active vault — tap to set up your family goal.',
                style: TextStyle(color: BondPal.muted, fontSize: 13),
              ),
            )
          else ...[
            Text(
              v.realWorldReward.trim().isEmpty
                  ? '(Pick a real-world reward)'
                  : v.realWorldReward,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: BondPal.dark),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: v.targetBondTokens == 0
                      ? 0.0
                      : (v.currentBondTokens / v.targetBondTokens).clamp(0.0, 1.0),
                ),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, val, __) => LinearProgressIndicator(
                  value: val,
                  minHeight: 12,
                  backgroundColor: BondPal.pink.withOpacity(0.10),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(BondPal.pink),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${v.currentBondTokens} / ${v.targetBondTokens} tokens',
                    style: const TextStyle(
                        fontSize: 12, color: BondPal.muted)),
                Text('${v.progressPct}%',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: BondPal.pink)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Streak card with tier badges ──────────────────────────────────────────

  Widget _streakCard() {
    return BondCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BondPal.amber.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: const Text('🔥', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              const Text('Family Streaks',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
            ],
          ),
          const SizedBox(height: 12),
          if (_streaks.isEmpty)
            const Text('No streaks yet — daily activity unlocks them.',
                style: TextStyle(color: BondPal.muted, fontSize: 13))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _streaks.map(_streakPill).toList(),
            ),
        ],
      ),
    );
  }

  Widget _streakPill(FamilyStreak s) {
    final tier = _tierFor(s.currentCount);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tier.color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tier.color.withOpacity(0.40)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(tier.emoji, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 6),
        Text(
          '${_streakLabel(s.streakType)} • ${s.currentCount}d',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: tier.color),
        ),
      ]),
    );
  }

  _Tier _tierFor(int count) {
    if (count >= 30) return _Tier('💎', BondPal.purpleDk);
    if (count >= 14) return _Tier('🥇', const Color(0xFFCFA02C));
    if (count >= 7)  return _Tier('🥈', const Color(0xFF8E96A6));
    if (count >= 3)  return _Tier('🥉', const Color(0xFFB47340));
    return _Tier('✨', BondPal.amber);
  }

  String _streakLabel(String type) {
    switch (type) {
      case 'SYNC_DAY':         return 'Sync';
      case 'KINDNESS_ACT':     return 'Kindness';
      case 'CO_ADVENTURE_WIN': return 'Quest';
      default:                 return type;
    }
  }

  // ── Quick actions grid (Kudos / Adventure / Cubby / Locker) ──────────────

  Widget _quickActions() {
    final items = [
      _QuickItem('Kudos', Icons.favorite_rounded, BondPal.pink, () => _push(KudosSendScreen(
        pairingId: widget.pairingId, parentId: widget.parentId, childId: widget.childId,
      ))),
      _QuickItem('Adventure', Icons.explore_rounded, BondPal.teal, () => _push(CoAdventureCreateScreen(
        pairingId: widget.pairingId,
      ))),
      _QuickItem('Surprise', Icons.card_giftcard_rounded, BondPal.amber, () => _push(SurpriseCubbyScreen(
        pairingId: widget.pairingId, parentId: widget.parentId, childId: widget.childId,
      ))),
      _QuickItem('Locker', Icons.lock_rounded, BondPal.purple, () => _push(LoveLockerScreen(
        pairingId: widget.pairingId,
      ))),
    ];
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 4,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.95,
      children: items.map((i) => _QuickActionTile(item: i)).toList(),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: filled
          ? ElevatedButton.icon(
              onPressed: onTap,
              icon: Icon(icon),
              label: Text(label),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            )
          : OutlinedButton.icon(
              onPressed: onTap,
              icon: Icon(icon),
              label: Text(label),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withOpacity(0.55)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
    );
  }
}

class _Tier {
  const _Tier(this.emoji, this.color);
  final String emoji;
  final Color color;
}

class _QuickItem {
  const _QuickItem(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.item});
  final _QuickItem item;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: item.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: item.color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: item.color.withOpacity(0.25)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36, height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: item.color.withOpacity(0.20),
                  shape: BoxShape.circle,
                ),
                child: Icon(item.icon, color: item.color, size: 18),
              ),
              const SizedBox(height: 6),
              Text(item.label,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: item.color)),
            ],
          ),
        ),
      ),
    );
  }
}
