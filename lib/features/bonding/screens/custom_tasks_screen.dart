// /custom-tasks — parent manages off-platform tasks the kid claims.
//
// CRUD against /v2/gamification/custom-tasks. Frequencies: DAILY, WEEKLY, ONE_TIME.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

class CustomTasksScreen extends StatefulWidget {
  const CustomTasksScreen({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<CustomTasksScreen> createState() => _CustomTasksScreenState();
}

class _CustomTasksScreenState extends State<CustomTasksScreen> {
  final _api = BondingApi();
  bool _loading = true;
  List<CustomTaskItem> _tasks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _api.customTasks(widget.pairingId, includeInactive: true);
    if (!mounted) return;
    setState(() {
      _tasks = list;
      _loading = false;
    });
  }

  Future<void> _addTaskDialog() async {
    final name = TextEditingController();
    final stars = TextEditingController(text: '5');
    String frequency = 'DAILY';
    final emoji = TextEditingController(text: '✅');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('New custom task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Task name',
                    hintText: 'Brush teeth, tidy room…',
                  ),
                ),
                TextField(
                  controller: emoji,
                  decoration: const InputDecoration(labelText: 'Emoji'),
                ),
                TextField(
                  controller: stars,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Reward in Stars'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: frequency,
                  decoration: const InputDecoration(labelText: 'How often'),
                  items: const [
                    DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                    DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')),
                    DropdownMenuItem(value: 'ONE_TIME', child: Text('One time')),
                  ],
                  onChanged: (v) => setStateDialog(() => frequency = v ?? 'DAILY'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty) return;

    final resp = await _api.createCustomTask(
      pairingId: widget.pairingId,
      name: name.text.trim(),
      rewardStars: int.tryParse(stars.text.trim()) ?? 5,
      frequency: frequency,
      emoji: emoji.text.trim().isEmpty ? '✅' : emoji.text.trim(),
    );
    if (!mounted) return;
    if (resp['detail'] != null && resp['detail'] != '') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${resp['detail']}')),
      );
      return;
    }
    await _load();
  }

  Future<void> _deactivate(CustomTaskItem task) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Pause this task?'),
        content: Text('The kid will no longer see "${task.name}" in their list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pause'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await _api.deactivateCustomTask(task.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _tasks.where((t) => t.active).toList();
    final paused = _tasks.where((t) => !t.active).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Custom Tasks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTaskDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(children: const [
                Padding(padding: EdgeInsets.all(80), child: Center(child: CircularProgressIndicator())),
              ])
            : _tasks.isEmpty
                ? ListView(children: const [
                    Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                        child: Text(
                          'No tasks yet. Tap "Add task" to create one.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ])
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (active.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Active',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold)),
                        ),
                        ...active.map((t) => _TaskTile(task: t, onPause: () => _deactivate(t))),
                      ],
                      if (paused.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Paused',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
                        ),
                        ...paused.map((t) => _TaskTile(task: t, onPause: null)),
                      ],
                      const SizedBox(height: 80),  // breathing room for FAB
                    ],
                  ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.onPause});
  final CustomTaskItem task;
  final VoidCallback? onPause;

  @override
  Widget build(BuildContext context) {
    final inactive = !task.active;
    return Card(
      child: ListTile(
        leading: Text(task.emoji, style: const TextStyle(fontSize: 28)),
        title: Text(
          task.name,
          style: TextStyle(
            color: inactive ? Colors.grey : null,
            decoration: inactive ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${task.frequency.toLowerCase()} • +${task.rewardStars}⭐'
          '${task.rewardGems > 0 ? ' +${task.rewardGems}💎' : ''}',
        ),
        trailing: onPause == null
            ? null
            : IconButton(
                icon: const Icon(Icons.pause_circle_outline),
                tooltip: 'Pause',
                onPressed: onPause,
              ),
      ),
    );
  }
}
