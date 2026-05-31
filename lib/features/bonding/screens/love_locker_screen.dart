// Love Locker — unified timeline of kudos, gifts, and co-adventure verifies.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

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
    setState(() { _timeline = merged; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Love Locker')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                itemCount: _timeline.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final item = _timeline[i];
                  if (item is SurpriseGift) {
                    return ListTile(
                      leading: const Icon(Icons.card_giftcard, color: Colors.deepOrange),
                      title: Text('Surprise: ${item.stars}⭐'),
                      subtitle: Text(item.voiceNote.isEmpty ? '' : item.voiceNote),
                      trailing: Text(item.status, style: const TextStyle(fontSize: 11)),
                    );
                  } else if (item is CoAdventure) {
                    return ListTile(
                      leading: const Icon(Icons.celebration, color: Colors.indigo),
                      title: Text('Adventure: ${item.title}'),
                      subtitle: Text(item.description),
                      trailing: Text(item.status, style: const TextStyle(fontSize: 11)),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
    );
  }
}
