import 'package:flutter/material.dart';

import '../data/bonding_api.dart';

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
    ('Movie night together', 30),
    ('Park day', 40),
    ('Special dessert', 25),
    ('New book of their choice', 60),
  ];

  @override
  void dispose() {
    _rewardCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rewardCtrl.text.trim().isEmpty) return;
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
      appBar: AppBar(title: const Text('Set up Family Vault')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Choose a real-world reward', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _presets.map((p) {
              return ActionChip(
                label: Text('${p.$1} (${p.$2})'),
                onPressed: () {
                  setState(() {
                    _rewardCtrl.text = p.$1;
                    _target = p.$2;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _rewardCtrl,
            decoration: const InputDecoration(
              labelText: 'Reward', border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
              labelText: 'Description (optional)', border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Text('BondToken target:'),
            const SizedBox(width: 12),
            Expanded(
              child: Slider(
                value: _target.toDouble(),
                min: 10, max: 150, divisions: 14,
                label: '$_target',
                onChanged: (v) => setState(() => _target = v.round()),
              ),
            ),
            Text('$_target'),
          ]),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save vault'),
          ),
        ],
      ),
    );
  }
}
