// Parent: manage the kid's Shop — approve time/prize requests and define prizes.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';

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
  bool _loading = true;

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
    if (!mounted) return;
    setState(() {
      _prizes = p;
      _redemptions = r;
      _passes = t;
      _loading = false;
    });
  }

  Future<void> _addPrizeDialog() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final gems = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New prize'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Prize name')),
          TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description (optional)')),
          TextField(
            controller: gems,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Cost in Gems'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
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

  @override
  Widget build(BuildContext context) {
    final pendingTime = _passes.where((p) => p['status'] == 'REQUESTED').toList();
    final pendingPrize = _redemptions.where((r) => r['status'] == 'REQUESTED').toList();
    final approvedPrize = _redemptions
        .where((r) => r['status'] == 'APPROVED' || r['status'] == 'RECEIVED')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prize Shop & Requests'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addPrizeDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add prize'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _title('⏱️ App-time requests'),
                  if (pendingTime.isEmpty)
                    _muted('No pending time requests.')
                  else
                    ...pendingTime.map(_timeRequestCard),
                  const SizedBox(height: 20),
                  _title('🎁 Prize requests'),
                  if (pendingPrize.isEmpty)
                    _muted('No pending prize requests.')
                  else
                    ...pendingPrize.map(_prizeRequestCard),
                  if (approvedPrize.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _muted('Approved / fulfilled'),
                    ...approvedPrize.map(_approvedRow),
                  ],
                  const SizedBox(height: 20),
                  _title('🏷️ Prizes you offer'),
                  if (_prizes.isEmpty)
                    _muted('No prizes yet — tap "Add prize".')
                  else
                    ..._prizes.map(_prizeCatalogRow),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      );

  Widget _muted(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(t, style: const TextStyle(color: Colors.black54)),
      );

  Widget _timeRequestCard(Map<String, dynamic> p) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.lock_clock, color: Colors.deepOrange),
        title: Text('${p['app_name'] ?? p['package_name']} — ${p['minutes']} min'),
        subtitle: Text('${p['stars_cost']} ⭐'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            icon: const Icon(Icons.check_circle, color: Colors.green),
            onPressed: () async {
              await _api.approveTimePass(p['id'] as String);
              await _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.cancel, color: Colors.red),
            onPressed: () async {
              await _api.denyTimePass(p['id'] as String);
              await _load();
            },
          ),
        ]),
      ),
    );
  }

  Widget _prizeRequestCard(Map<String, dynamic> r) {
    final paid = r['paid_currency'] == 'STARS' ? '${r['stars_spent']} ⭐' : '${r['gems_spent']} 💎';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.card_giftcard, color: Colors.purple),
        title: Text(r['prize_name'] as String),
        subtitle: Text('Paid $paid'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            icon: const Icon(Icons.check_circle, color: Colors.green),
            onPressed: () async {
              await _api.approveRedemption(r['id'] as String);
              await _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.cancel, color: Colors.red),
            onPressed: () async {
              await _api.denyRedemption(r['id'] as String);
              await _load();
            },
          ),
        ]),
      ),
    );
  }

  Widget _approvedRow(Map<String, dynamic> r) {
    final received = r['status'] == 'RECEIVED';
    return ListTile(
      dense: true,
      leading: Icon(received ? Icons.done_all : Icons.hourglass_bottom,
          color: received ? Colors.blue : Colors.amber),
      title: Text(r['prize_name'] as String),
      subtitle: Text(received ? 'Child confirmed received' : 'Waiting for child to confirm receipt'),
    );
  }

  Widget _prizeCatalogRow(Map<String, dynamic> p) {
    return Card(
      child: ListTile(
        title: Text(p['name'] as String),
        subtitle: Text('${p['gem_cost']} 💎'
            '${(p['description'] as String?)?.isNotEmpty == true ? ' · ${p['description']}' : ''}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            await _api.deactivatePrize(p['id'] as String);
            await _load();
          },
        ),
      ),
    );
  }
}
