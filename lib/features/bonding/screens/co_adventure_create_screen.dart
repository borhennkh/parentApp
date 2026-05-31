import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

class CoAdventureCreateScreen extends StatefulWidget {
  const CoAdventureCreateScreen({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<CoAdventureCreateScreen> createState() => _CoAdventureCreateScreenState();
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
    ('Read a story together', 'Take turns reading a chapter at bedtime.'),
    ('Move Together', '5 minutes of jumping jacks side-by-side.'),
    ('Art Drop', 'Both draw something — swap and react.'),
  ];

  @override
  void initState() {
    super.initState();
    _loadOpen();
  }

  Future<void> _loadOpen() async {
    final r = await _api.coAdventuresLog(widget.pairingId);
    if (!mounted) return;
    setState(() => _open = r.where((a) => a.status != 'VERIFIED' && a.status != 'EXPIRED').toList());
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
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
      appBar: AppBar(title: const Text('New Co-Adventure')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_open.isNotEmpty) ...[
            const Text('Awaiting your verification', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ..._open.map((a) => Card(
                  child: ListTile(
                    title: Text(a.title),
                    subtitle: Text('${a.status} • ${a.rewardStars}⭐ / ${a.rewardGems}💎'),
                    trailing: a.status == 'CHILD_DONE'
                        ? FilledButton(
                            onPressed: () async {
                              await _api.verifyCoAdventure(a.id);
                              _loadOpen();
                            },
                            child: const Text('Verify'),
                          )
                        : null,
                  ),
                )),
            const Divider(height: 32),
          ],
          const Text('Templates', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: _templates.map((t) => ActionChip(
                  label: Text(t.$1),
                  onPressed: () => setState(() {
                    _title.text = t.$1;
                    _desc.text = t.$2;
                  }),
                )).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _desc,
            decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Icon(Icons.star, color: Colors.amber),
            Expanded(
              child: Slider(
                value: _stars.toDouble(), min: 1, max: 10, divisions: 9,
                label: '$_stars',
                onChanged: (v) => setState(() => _stars = v.round()),
              ),
            ),
            Text('$_stars Stars'),
          ]),
          Row(children: [
            const Icon(Icons.diamond, color: Colors.cyan),
            Expanded(
              child: Slider(
                value: _gems.toDouble(), min: 0, max: 5, divisions: 5,
                label: '$_gems',
                onChanged: (v) => setState(() => _gems = v.round()),
              ),
            ),
            Text('$_gems Gems'),
          ]),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Create adventure'),
          ),
        ],
      ),
    );
  }
}
