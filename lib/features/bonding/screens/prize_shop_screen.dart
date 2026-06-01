// Parent: manage the kid's Shop — approve time/prize requests, define
// prizes, configure HYBRID per-app approval mode.
//
// Modern layout:
//   • Purple hero with "N actions waiting" headline
//   • Section: NEEDS ATTENTION — pending time-pass + prize requests
//   • Section: IN DELIVERY — approved redemptions waiting for child receipt
//   • Section: PRIZE CATALOG — parent-defined prizes (Gems)
//   • Section: APP TIME SETTINGS — pairing-wide default + per-app overrides

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../widgets/bond_design.dart';

class PrizeShopScreen extends StatefulWidget {
  const PrizeShopScreen({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<PrizeShopScreen> createState() => _PrizeShopScreenState();
}

class _PrizeShopScreenState extends State<PrizeShopScreen> {
  final _api = BondingApi();
  List<Map<String, dynamic>> _prizes = const [];
  List<Map<String, dynamic>> _redemptions = const [];
  List<Map<String, dynamic>> _passes = const [];
  List<Map<String, dynamic>> _policies = const [];
  bool _loading = true;

  // Convenience derivations
  List<Map<String, dynamic>> get _pendingTime =>
      _passes.where((p) => p['status'] == 'REQUESTED').toList();
  List<Map<String, dynamic>> get _pendingPrize =>
      _redemptions.where((r) => r['status'] == 'REQUESTED').toList();
  List<Map<String, dynamic>> get _inDelivery =>
      _redemptions.where((r) => r['status'] == 'APPROVED').toList();
  int get _pendingCount => _pendingTime.length + _pendingPrize.length;

  String get _defaultMode {
    for (final p in _policies) {
      if ((p['package_name'] ?? '').toString().isEmpty) {
        return (p['mode'] ?? 'AUTO') as String;
      }
    }
    return 'AUTO';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await _api.prizes(widget.pairingId);
    final r = await _api.redemptions(widget.pairingId);
    final t = await _api.timePasses(widget.pairingId);
    final pol = await _api.timePassPolicies(widget.pairingId);
    if (!mounted) return;
    setState(() {
      _prizes = p;
      _redemptions = r;
      _passes = t;
      _policies = pol;
      _loading = false;
    });
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  Future<void> _addPrizeDialog() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final gems = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22)),
        title: const Text('New prize',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: BondPal.dark)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Prize name',
                hintText: 'Ice cream, movie night...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: desc,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: gems,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cost in Gems 💎',
                border: OutlineInputBorder(),
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: BondPal.purple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final cost = int.tryParse(gems.text.trim()) ?? 1;
    if (name.text.trim().isEmpty) return;
    await _api.createPrize(
      pairingId: widget.pairingId,
      name: name.text.trim(),
      gemCost: cost < 1 ? 1 : cost,
      description: desc.text.trim(),
    );
    await _load();
  }

  Future<void> _setDefault(String mode) async {
    await _api.setTimePassPolicy(
      pairingId: widget.pairingId,
      packageName: '',
      mode: mode,
    );
    await _load();
  }

  Future<void> _setPackageMode(String packageName, String mode) async {
    await _api.setTimePassPolicy(
      pairingId: widget.pairingId,
      packageName: packageName,
      mode: mode,
    );
    await _load();
  }

  Future<void> _addPackageOverrideDialog() async {
    final pkg = TextEditingController();
    String mode = 'ASK';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22)),
          title: const Text('Per-app rule',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: BondPal.dark)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: pkg,
              decoration: const InputDecoration(
                labelText: 'Package name',
                hintText: 'com.youtube.android',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: mode,
              decoration: const InputDecoration(
                labelText: 'Mode',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                    value: 'AUTO', child: Text('Auto-approve (instant)')),
                DropdownMenuItem(
                    value: 'ASK', child: Text('Require my approval')),
              ],
              onChanged: (v) => setStateDialog(() => mode = v ?? 'ASK'),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: BondPal.purple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || pkg.text.trim().isEmpty) return;
    await _setPackageMode(pkg.text.trim(), mode);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final packageOverrides = _policies
        .where((p) => (p['package_name'] ?? '').toString().isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: BondPal.bg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BondPal.purple,
        foregroundColor: Colors.white,
        onPressed: _addPrizeDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add prize',
            style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        color: BondPal.purple,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: BondHero(
                title: 'Prize Shop',
                subtitle: _loading
                    ? 'Loading…'
                    : (_pendingCount == 0
                        ? 'All caught up — no requests waiting'
                        : '$_pendingCount action${_pendingCount == 1 ? '' : 's'} waiting'),
                emoji: '🛒',
                height: 180,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, __) => const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: BondCard(
                        child: BondSkeleton(width: double.infinity, height: 40),
                      ),
                    ),
                    childCount: 3,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // 1) NEEDS ATTENTION
                    if (_pendingCount > 0) ...[
                      BondSectionTitle(
                        'NEEDS YOUR ATTENTION',
                        trailing: _CountBadge(value: _pendingCount, color: BondPal.danger),
                      ),
                      ..._pendingTime.map((p) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TimeRequestCard(
                              p: p,
                              onApprove: () async {
                                await _api.approveTimePass(p['id'] as String);
                                await _load();
                              },
                              onDeny: () async {
                                await _api.denyTimePass(p['id'] as String);
                                await _load();
                              },
                            ),
                          )),
                      ..._pendingPrize.map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _PrizeRequestCard(
                              r: r,
                              onApprove: () async {
                                await _api.approveRedemption(r['id'] as String);
                                await _load();
                              },
                              onDeny: () async {
                                await _api.denyRedemption(r['id'] as String);
                                await _load();
                              },
                            ),
                          )),
                      const SizedBox(height: 18),
                    ],
                    // 2) IN DELIVERY
                    if (_inDelivery.isNotEmpty) ...[
                      const BondSectionTitle('IN DELIVERY'),
                      ..._inDelivery.map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _InDeliveryRow(r: r),
                          )),
                      const SizedBox(height: 18),
                    ],
                    // 3) PRIZE CATALOG
                    BondSectionTitle('PRIZE CATALOG',
                        trailing: TextButton.icon(
                          onPressed: _addPrizeDialog,
                          style: TextButton.styleFrom(
                            foregroundColor: BondPal.purple,
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Add'),
                        )),
                    if (_prizes.isEmpty)
                      BondCard(
                        child: Row(children: [
                          Container(
                            width: 40, height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: BondPal.pink.withOpacity(0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.card_giftcard_rounded,
                                color: BondPal.pink, size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              "No prizes yet — add an ice cream, movie night, or anything your kid would love to earn.",
                              style: TextStyle(
                                  fontSize: 13,
                                  color: BondPal.muted,
                                  height: 1.4),
                            ),
                          ),
                        ]),
                      )
                    else
                      ..._prizes.map((p) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _PrizeCatalogRow(
                              p: p,
                              onDelete: () async {
                                await _api.deactivatePrize(p['id'] as String);
                                await _load();
                              },
                            ),
                          )),
                    const SizedBox(height: 18),
                    // 4) APP TIME SETTINGS
                    BondSectionTitle('APP TIME SETTINGS',
                        trailing: TextButton.icon(
                          onPressed: _addPackageOverrideDialog,
                          style: TextButton.styleFrom(
                            foregroundColor: BondPal.purple,
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Per-app rule'),
                        )),
                    BondCard(
                      child: Column(children: [
                        _DefaultModeRow(
                          mode: _defaultMode,
                          onChanged: _setDefault,
                        ),
                        if (packageOverrides.isNotEmpty) ...[
                          const Divider(
                              color: BondPal.border, height: 24),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Per-app overrides',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: BondPal.muted,
                                    letterSpacing: 0.6),
                              ),
                            ),
                          ),
                          ...packageOverrides.map((p) => _PackageOverrideRow(
                                p: p,
                                onChanged: (mode) => _setPackageMode(
                                    p['package_name'] as String, mode),
                                onDelete: () async {
                                  await _api
                                      .deleteTimePassPolicy(p['id'] as String);
                                  await _load();
                                },
                              )),
                        ],
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Components ─────────────────────────────────────────────────────────────

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.value, required this.color});
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text('$value',
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
      );
}

class _TimeRequestCard extends StatelessWidget {
  const _TimeRequestCard(
      {required this.p, required this.onApprove, required this.onDeny});
  final Map<String, dynamic> p;
  final VoidCallback onApprove;
  final VoidCallback onDeny;
  @override
  Widget build(BuildContext context) {
    final name = (p['app_name'] ?? p['package_name']) as String;
    final minutes = p['minutes'] as int;
    final cost = p['stars_cost'] as int;
    return BondCard(
      child: Row(children: [
        Container(
          width: 44, height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.amber.withOpacity(0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.lock_clock_rounded,
              color: BondPal.amber, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              Text('$minutes min · $cost⭐',
                  style: const TextStyle(
                      fontSize: 12, color: BondPal.muted)),
            ],
          ),
        ),
        _ActionBtn(
            icon: Icons.close_rounded,
            color: BondPal.danger,
            onTap: onDeny),
        const SizedBox(width: 6),
        _ActionBtn(
            icon: Icons.check_rounded,
            color: BondPal.success,
            onTap: onApprove,
            filled: true),
      ]),
    );
  }
}

class _PrizeRequestCard extends StatelessWidget {
  const _PrizeRequestCard(
      {required this.r, required this.onApprove, required this.onDeny});
  final Map<String, dynamic> r;
  final VoidCallback onApprove;
  final VoidCallback onDeny;
  @override
  Widget build(BuildContext context) {
    final paid = r['paid_currency'] == 'STARS'
        ? '${r['stars_spent']} ⭐'
        : '${r['gems_spent']} 💎';
    return BondCard(
      child: Row(children: [
        Container(
          width: 44, height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.pink.withOpacity(0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.card_giftcard_rounded,
              color: BondPal.pink, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['prize_name'] as String,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              Text('Paid $paid',
                  style: const TextStyle(
                      fontSize: 12, color: BondPal.muted)),
            ],
          ),
        ),
        _ActionBtn(
            icon: Icons.close_rounded,
            color: BondPal.danger,
            onTap: onDeny),
        const SizedBox(width: 6),
        _ActionBtn(
            icon: Icons.check_rounded,
            color: BondPal.success,
            onTap: onApprove,
            filled: true),
      ]),
    );
  }
}

class _InDeliveryRow extends StatelessWidget {
  const _InDeliveryRow({required this.r});
  final Map<String, dynamic> r;
  @override
  Widget build(BuildContext context) {
    return BondCard(
      child: Row(children: [
        Container(
          width: 36, height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.amber.withOpacity(0.14),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.local_shipping_rounded,
              color: BondPal.amber, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['prize_name'] as String,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              const Text("Waiting for your kid to confirm receipt",
                  style: TextStyle(
                      fontSize: 11, color: BondPal.muted)),
            ],
          ),
        ),
      ]),
    );
  }
}

class _PrizeCatalogRow extends StatelessWidget {
  const _PrizeCatalogRow({required this.p, required this.onDelete});
  final Map<String, dynamic> p;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final desc = (p['description'] as String?) ?? '';
    return BondCard(
      child: Row(children: [
        Container(
          width: 40, height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: BondPal.purpleGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.card_giftcard_rounded,
              color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p['name'] as String,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              const SizedBox(height: 2),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: BondPal.gemBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${p['gem_cost']} 💎',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: BondPal.gemBlue)),
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(desc,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: BondPal.muted)),
                  ),
                ],
              ]),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded,
              color: BondPal.muted, size: 20),
          onPressed: onDelete,
        ),
      ]),
    );
  }
}

class _DefaultModeRow extends StatelessWidget {
  const _DefaultModeRow({required this.mode, required this.onChanged});
  final String mode;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final isAuto = mode == 'AUTO';
    return Row(
      children: [
        Container(
          width: 36, height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BondPal.teal.withOpacity(0.14),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.tune_rounded,
              color: BondPal.teal, size: 18),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Default for all apps',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: BondPal.dark)),
              SizedBox(height: 2),
              Text(
                'How blocked-app time purchases are handled by default',
                style: TextStyle(
                    fontSize: 11, color: BondPal.muted, height: 1.3),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _ModeSegmented(
          mode: mode,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _PackageOverrideRow extends StatelessWidget {
  const _PackageOverrideRow({
    required this.p,
    required this.onChanged,
    required this.onDelete,
  });
  final Map<String, dynamic> p;
  final ValueChanged<String> onChanged;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final pkg = (p['package_name'] ?? '') as String;
    final mode = (p['mode'] ?? 'AUTO') as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Text(pkg,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: BondPal.dark)),
        ),
        const SizedBox(width: 8),
        _ModeSegmented(mode: mode, onChanged: onChanged),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.close_rounded,
              color: BondPal.muted, size: 18),
          onPressed: onDelete,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
      ]),
    );
  }
}

class _ModeSegmented extends StatelessWidget {
  const _ModeSegmented({required this.mode, required this.onChanged});
  final String mode;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: BondPal.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BondPal.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _segment('AUTO', '⚡ Auto', BondPal.success),
        _segment('ASK', '🙋 Ask', BondPal.amber),
      ]),
    );
  }

  Widget _segment(String value, String label, Color activeColor) {
    final isActive = mode == value;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isActive ? Colors.white : BondPal.muted),
        ),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.icon,
    required this.color,
    required this.onTap,
    this.filled = false,
  });
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? color : color.withOpacity(0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon,
              size: 18, color: filled ? Colors.white : color),
        ),
      ),
    );
  }
}
