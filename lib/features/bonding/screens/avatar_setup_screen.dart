import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

class AvatarSetupScreen extends StatefulWidget {
  const AvatarSetupScreen({super.key, required this.parentId});
  final String parentId;

  @override
  State<AvatarSetupScreen> createState() => _AvatarSetupScreenState();
}

class _AvatarSetupScreenState extends State<AvatarSetupScreen> {
  final _api = BondingApi();
  String _animal = 'WISE_OWL';
  String _color = 'warm_amber';
  ParentAvatar? _saved;
  bool _saving = false;

  static const _animals = [
    ('WISE_OWL', '🦉 Wise Owl'),
    ('BRAVE_FOX', '🦊 Brave Fox'),
    ('GENTLE_BEAR', '🐻 Gentle Bear'),
    ('PLAYFUL_RABBIT', '🐰 Playful Rabbit'),
    ('CURIOUS_CAT', '🐱 Curious Cat'),
  ];

  static const _colors = [
    ('warm_amber', Color(0xFFFFB74D)),
    ('cool_teal', Color(0xFF26A69A)),
    ('soft_pink', Color(0xFFF48FB1)),
    ('forest_green', Color(0xFF66BB6A)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await _api.avatar(widget.parentId);
    if (!mounted || a == null) return;
    setState(() {
      _saved = a;
      _animal = a.animalKey;
      _color = a.colorScheme;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final result = await _api.upsertAvatar(
      parentId: widget.parentId, animalKey: _animal, colorScheme: _color,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Story Avatar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Choose your animal', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _animals.map((a) => ChoiceChip(
              label: Text(a.$2),
              selected: _animal == a.$1,
              onSelected: (_) => setState(() => _animal = a.$1),
            )).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Color scheme', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: _colors.map((c) => GestureDetector(
              onTap: () => setState(() => _color = c.$1),
              child: Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: c.$2, shape: BoxShape.circle,
                  border: Border.all(color: _color == c.$1 ? Colors.black : Colors.transparent, width: 3),
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : (_saved == null ? 'Create avatar' : 'Update avatar')),
          ),
          const SizedBox(height: 12),
          if (_saved != null)
            Card(
              color: Colors.green.shade50,
              child: const ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text('Avatar saved'),
                subtitle: Text('Used by the Storyteller when AVATAR_IN_STORY power is active.'),
              ),
            ),
        ],
      ),
    );
  }
}
