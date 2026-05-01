import 'package:flutter/material.dart';
import '../services/story_ai_service.dart';

class MoralDashboardScreen extends StatefulWidget {
  final String sessionId;

  const MoralDashboardScreen({super.key, required this.sessionId});

  @override
  State<MoralDashboardScreen> createState() => _MoralDashboardScreenState();
}

class _MoralDashboardScreenState extends State<MoralDashboardScreen> {
  final StoryAiService _service = StoryAiService();
  Map<String, dynamic>? _worldState;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ws = await _service.getWorldState(widget.sessionId);
    if (mounted) {
      setState(() {
        _worldState = ws;
        _isLoading = false;
        _error = ws == null ? 'Could not load story report.' : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3FF),
      appBar: AppBar(
        title: const Text('Story Report'),
        backgroundColor: const Color(0xFF7A5AF8),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7A5AF8)))
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(fontSize: 16)))
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    final ws = _worldState!;
    final moralLessons = List<String>.from(ws['moral_lessons'] ?? []);
    final childChoices = List<String>.from(ws['child_choices'] ?? []);
    final plotSoFar = ws['plot_so_far'] as String? ?? '';
    final theme = ws['theme'] as String? ?? '';
    final characters = ws['characters'] as List<dynamic>? ?? [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        // Header
        Text(
          theme.isNotEmpty ? '📖  A $theme Story' : '📖  Story Complete',
          style: const TextStyle(fontSize: 13, color: Color(0xFF7A5AF8), fontWeight: FontWeight.w600, letterSpacing: 0.5),
        ),
        const SizedBox(height: 6),
        const Text(
          'Moral Journey Report',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF2D1B69)),
        ),
        const SizedBox(height: 4),
        const Text(
          'Here\'s what your child experienced and learned.',
          style: TextStyle(fontSize: 14, color: Colors.black54),
        ),
        const SizedBox(height: 28),

        // Characters
        if (characters.isNotEmpty) ...[
          _DashboardSection(
            icon: Icons.people_alt_outlined,
            title: 'Characters',
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: characters.map((c) {
                return Chip(
                  avatar: const Icon(Icons.pets, size: 16, color: Color(0xFF7A5AF8)),
                  label: Text('${c['name']} the ${c['species']}'),
                  backgroundColor: const Color(0xFF7A5AF8).withValues(alpha: 0.1),
                  labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF2D1B69)),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Plot summary
        if (plotSoFar.isNotEmpty) ...[
          _DashboardSection(
            icon: Icons.auto_stories_outlined,
            title: 'Story Summary',
            child: Text(
              plotSoFar,
              style: const TextStyle(fontSize: 15, height: 1.6, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Moral lessons
        if (moralLessons.isNotEmpty) ...[
          _DashboardSection(
            icon: Icons.lightbulb_outline,
            title: 'What the Story Taught',
            child: Column(
              children: moralLessons
                  .map((lesson) => _BulletRow(
                        text: lesson,
                        bulletColor: const Color(0xFFFFA726),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Child choices
        if (childChoices.isNotEmpty) ...[
          _DashboardSection(
            icon: Icons.touch_app_outlined,
            title: 'Choices Your Child Made',
            child: Column(
              children: childChoices
                  .map((choice) => _BulletRow(
                        text: choice,
                        bulletColor: const Color(0xFF7A5AF8),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Insight summary card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7A5AF8), Color(0xFF9B7BFF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Text('🌟', style: TextStyle(fontSize: 32)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Great adventure!',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your child made ${childChoices.length} choices and learned ${moralLessons.length} lesson${moralLessons.length == 1 ? '' : 's'}.',
                      style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Subwidgets ────────────────────────────────────────────────────────────────

class _DashboardSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _DashboardSection({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF7A5AF8), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2D1B69)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  final String text;
  final Color bulletColor;

  const _BulletRow({required this.text, required this.bulletColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: CircleAvatar(radius: 4, backgroundColor: bulletColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87)),
          ),
        ],
      ),
    );
  }
}
