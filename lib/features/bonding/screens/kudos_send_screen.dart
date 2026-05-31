import 'package:flutter/material.dart';

import '../data/bonding_api.dart';

class KudosSendScreen extends StatefulWidget {
  const KudosSendScreen({super.key, required this.pairingId, required this.parentId, required this.childId});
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

  static const _stickers = [
    ('thumbs_up', '👍'),
    ('high_five', '🙌'),
    ('heart', '❤️'),
    ('star', '⭐'),
    ('hug', '🤗'),
    ('strong', '💪'),
  ];

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send(String type) async {
    setState(() { _sending = true; _statusMsg = null; });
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
      _statusMsg = ok ? 'Sent! ✨' : 'Could not send. Try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send Kudos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Pick a sticker', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12, runSpacing: 12,
            children: _stickers.map((s) => GestureDetector(
              onTap: () => setState(() => _selectedPreset = s.$1),
              child: Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  color: _selectedPreset == s.$1 ? Colors.amber.shade100 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _selectedPreset == s.$1 ? Colors.amber : Colors.transparent, width: 2),
                ),
                child: Center(child: Text(s.$2, style: const TextStyle(fontSize: 30))),
              ),
            )).toList(),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _msg,
            decoration: const InputDecoration(
              labelText: 'Optional note', border: OutlineInputBorder(),
            ),
            maxLines: 2,
            maxLength: 100,
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            icon: const Icon(Icons.send),
            label: const Text('Send sticker kudos'),
            onPressed: _sending ? null : () => _send('STICKER'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.bolt),
            label: const Text('Send preset animation'),
            onPressed: _sending ? null : () => _send('PRESET_ANIMATION'),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 12),
            Center(child: Text(_statusMsg!, style: const TextStyle(color: Colors.green))),
          ],
        ],
      ),
    );
  }
}
