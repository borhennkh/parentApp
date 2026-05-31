import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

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
      _flash = ok ? 'Sent! ✨' : 'Throttled (1 gift / 24h, max 25 stars).';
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
      appBar: AppBar(title: const Text('Surprise Cubby')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.deepOrange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Send a Surprise', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Icon(Icons.star, color: Colors.amber),
                    Expanded(
                      child: Slider(
                        value: _stars.toDouble(), min: 1, max: 25, divisions: 24,
                        label: '$_stars',
                        onChanged: (v) => setState(() => _stars = v.round()),
                      ),
                    ),
                    Text('$_stars  ⭐'),
                  ]),
                  TextField(
                    controller: _note,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Voice / note', border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _sending ? null : _send,
                    child: Text(_sending ? 'Sending…' : 'Send gift'),
                  ),
                  if (_flash != null) ...[
                    const SizedBox(height: 6),
                    Text(_flash!, style: TextStyle(color: _flash!.contains('Throttled') ? Colors.red : Colors.green)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('History', style: TextStyle(fontWeight: FontWeight.bold)),
          ..._history.map((g) => Card(
                child: ListTile(
                  leading: Icon(Icons.card_giftcard,
                      color: g.status == 'SEEN' ? Colors.green : Colors.deepOrange),
                  title: Text('${g.stars} stars'),
                  subtitle: Text(g.voiceNote.isEmpty ? g.createdAt.toString() : g.voiceNote),
                  trailing: Text(g.status, style: const TextStyle(fontSize: 11)),
                ),
              )),
        ],
      ),
    );
  }
}
