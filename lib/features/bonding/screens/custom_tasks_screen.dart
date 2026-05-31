// /custom-tasks — parent manages off-platform tasks the kid claims.
//
// Modern design: gradient hero, frequency chips per task, FAB-extended for
// add, color-coded by status (active vs paused), per-task swipe affordance.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';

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
    HapticFeedback.selectionClick();
    final name = TextEditingController();
    final stars = TextEditingController(text: '5');
    String frequency = 'DAILY';
    final emoji = TextEditingController(text: '✅');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22)),
          title: const Text('New custom task',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: BondPal.dark)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Task name',
                    hintText: 'Brush teeth, tidy room…',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emoji,
                  decoration: const InputDecoration(
                    labelText: 'Emoji',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: stars,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Reward in Stars',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: frequency,
                  decoration: const InputDecoration(
                    labelText: 'How often',
                    border: OutlineInputBorder(),
                  ),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: BondPal.purple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;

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
    HapticFeedback.selectionClick();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22)),
        title: const Text('Pause this task?'),
        content: Text('The kid will no longer see "${task.name}" in their list.'),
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
      backgroundColor: BondPal.bg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BondPal.purple,
        foregroundColor: Colors.white,
        onPressed: _addTaskDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add task',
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
                title: 'Custom Tasks',
                subtitle: _loading
                    ? 'Loading…'
                    : '${active.length} active • ${paused.length} paused',
                emoji: '✅',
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
                        child: Row(children: [
                          BondSkeleton(width: 36, height: 36, radius: 18),
                          SizedBox(width: 12),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BondSkeleton(width: 140, height: 14),
                              SizedBox(height: 6),
                              BondSkeleton(width: 90, height: 11),
                            ],
                          )),
                        ]),
                      ),
                    ),
                    childCount: 3,
                  ),
                ),
              )
            else if (_tasks.isEmpty)
              SliverFillRemaining(
                child: BondEmptyState(
                  emoji: '📝',
                  title: 'No tasks yet',
                  hint: 'Add a custom task so your kid can earn Stars for things like brushing teeth or tidying their room.',
                  ctaLabel: 'Create one',
                  onCta: _addTaskDialog,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (active.isNotEmpty) ...[
                      const BondSectionTitle('ACTIVE'),
                      ...active.map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TaskTile(task: t, onPause: () => _deactivate(t)),
                          )),
                    ],
                    if (paused.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const BondSectionTitle('PAUSED'),
                      ...paused.map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TaskTile(task: t, onPause: null),
                          )),
                    ],
                  ]),
                ),
              ),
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
    return BondCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: inactive
                  ? BondPal.muted.withOpacity(0.12)
                  : BondPal.purple.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Opacity(
              opacity: inactive ? 0.5 : 1,
              child: Text(task.emoji, style: const TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: inactive ? BondPal.muted : BondPal.dark,
                    decoration: inactive ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  _frequencyChip(task.frequency),
                  const SizedBox(width: 6),
                  _rewardChip('⭐', task.rewardStars),
                  if (task.rewardGems > 0) ...[
                    const SizedBox(width: 6),
                    _rewardChip('💎', task.rewardGems),
                  ],
                ]),
              ],
            ),
          ),
          if (onPause != null)
            IconButton(
              icon: const Icon(Icons.pause_circle_outline_rounded,
                  color: BondPal.muted, size: 22),
              tooltip: 'Pause',
              onPressed: onPause,
            ),
        ],
      ),
    );
  }

  Widget _frequencyChip(String freq) {
    Color c;
    String label;
    switch (freq) {
      case 'WEEKLY':   c = BondPal.teal;  label = 'Weekly';  break;
      case 'ONE_TIME': c = BondPal.amber; label = 'Once';    break;
      default:         c = BondPal.purple; label = 'Daily';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w700, color: c)),
    );
  }

  Widget _rewardChip(String emoji, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: BondPal.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BondPal.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 10)),
          const SizedBox(width: 2),
          Text('+$value',
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: BondPal.dark)),
        ],
      ),
    );
  }
}
