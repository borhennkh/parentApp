import 'package:flutter/material.dart';
import '../services/story_ai_service.dart';
import 'moral_dashboard_screen.dart';

class DailyConfigScreen extends StatefulWidget {
  final String childId;
  final String parentId;

  const DailyConfigScreen({
    super.key,
    required this.childId,
    required this.parentId,
  });

  @override
  State<DailyConfigScreen> createState() => _DailyConfigScreenState();
}

class _DailyConfigScreenState extends State<DailyConfigScreen> {
  final StoryAiService _service = StoryAiService();

  // Form state
  String _activeTheme = 'Facing Fear';
  int _characterCount = 3;
  String _valueFocus = 'friendship';
  String _ageGroup = '7-9';
  List<String> _selectedSpecies = ['Night Hag'];

  // Session status state
  Map<String, dynamic>? _latestSession;
  bool _loadingSession = true;
  bool _isSaving = false;
  bool _justGenerated = false;

  static const _themes = ['Mischief', 'Discovery', 'Courage', 'Facing Fear'];
  static const _speciesOptions = ['Demon', 'Fairy', 'Dragon', 'Unicorn', 'Night Hag'];
  static const _ageGroups = ['4-6', '7-9', '10-12'];

  @override
  void initState() {
    super.initState();
    _loadLatestSession();
  }

  Future<void> _loadLatestSession() async {
    final session = await _service.getLatestSession(widget.childId);
    if (mounted) setState(() { _latestSession = session; _loadingSession = false; });
  }

  Future<void> _saveAndGenerate() async {
    if (_selectedSpecies.isEmpty) return;
    setState(() => _isSaving = true);

    // 1. Save config → get configId
    final config = await _service.createDailyConfig(
      parentId: widget.parentId,
      childId: widget.childId,
      activeTheme: _activeTheme,
      selectedSpecies: _selectedSpecies,
      characterCount: _characterCount,
      valueFocus: _valueFocus,
      ageGroup: _ageGroup,
    );

    if (config == null) {
      setState(() => _isSaving = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save configuration.')),
      );
      return;
    }

    // 2. Start session generation in the background
    final session = await _service.createSession(
      configId: config['id'],
      childId: widget.childId,
      theme: _activeTheme,
      selectedSpecies: _selectedSpecies,
      characterCount: _characterCount,
      valueFocus: _valueFocus,
      ageGroup: _ageGroup,
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _justGenerated = true;
      _latestSession = session != null
          ? {
              'session_id': session['session_id'],
              'status': 'generating',
            }
          : null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(session != null
            ? '✅ Story generation started! It will be ready in a few minutes.'
            : '⚠️ Config saved, but session failed to start.'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Storyteller Settings'),
        backgroundColor: const Color(0xFF7A5AF8),
        foregroundColor: Colors.white,
      ),
      body: _isSaving
          ? _buildSavingState()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Session status card
                if (!_loadingSession) _buildSessionCard(),
                const SizedBox(height: 24),

                // ── Form fields ──────────────────────────────────────────────
                _SectionLabel('Story Theme'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _activeTheme,
                  decoration: _inputDecoration(),
                  items: _themes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (val) { if (val != null) setState(() => _activeTheme = val); },
                ),
                const SizedBox(height: 20),

                _SectionLabel('Value to Teach'),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: _valueFocus,
                  decoration: _inputDecoration(hint: 'e.g., courage, forgiveness, kindness'),
                  onChanged: (val) => _valueFocus = val,
                ),
                const SizedBox(height: 20),

                _SectionLabel("Child's Age Group"),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _ageGroup,
                  decoration: _inputDecoration(),
                  items: _ageGroups
                      .map((a) => DropdownMenuItem(value: a, child: Text('$a years')))
                      .toList(),
                  onChanged: (val) { if (val != null) setState(() => _ageGroup = val); },
                ),
                const SizedBox(height: 20),

                _SectionLabel('Number of Characters  •  $_characterCount'),
                Slider(
                  value: _characterCount.toDouble(),
                  min: 1, max: 5, divisions: 4,
                  activeColor: const Color(0xFF7A5AF8),
                  label: _characterCount.toString(),
                  onChanged: (val) => setState(() => _characterCount = val.toInt()),
                ),
                const SizedBox(height: 20),

                _SectionLabel('Character Species'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _speciesOptions.map((s) {
                    final selected = _selectedSpecies.contains(s);
                    return FilterChip(
                      label: Text(s),
                      selected: selected,
                      selectedColor: const Color(0xFF7A5AF8).withValues(alpha: 0.15),
                      checkmarkColor: const Color(0xFF7A5AF8),
                      onSelected: (v) => setState(() {
                        v ? _selectedSpecies.add(s) : _selectedSpecies.remove(s);
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 36),

                // Save & Generate button
                ElevatedButton.icon(
                  onPressed: _selectedSpecies.isEmpty ? null : _saveAndGenerate,
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text(
                    'Save & Generate Story',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7A5AF8),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
    );
  }

  Widget _buildSavingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF7A5AF8)),
          SizedBox(height: 20),
          Text('Saving and starting generation...', style: TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildSessionCard() {
    if (_latestSession == null && !_justGenerated) {
      return _StatusCard(
        icon: Icons.hourglass_empty,
        iconColor: Colors.grey,
        title: 'No story generated yet',
        subtitle: 'Configure settings below and tap "Save & Generate Story".',
      );
    }

    final status = _latestSession?['status'] as String? ?? 'generating';

    if (status == 'generating') {
      return _StatusCard(
        icon: Icons.auto_awesome,
        iconColor: const Color(0xFFFFA726),
        title: 'Story is being generated ✨',
        subtitle: 'Should be ready in a few minutes. Your child can start once it\'s ready.',
      );
    }

    if (status == 'ready' || status == 'in_progress') {
      return _StatusCard(
        icon: Icons.check_circle,
        iconColor: Colors.green,
        title: 'Story is ready!',
        subtitle: 'Your child can now start reading their adventure.',
      );
    }

    if (status == 'completed') {
      final sessionId = _latestSession!['session_id'] as String;
      return _StatusCard(
        icon: Icons.menu_book,
        iconColor: const Color(0xFF7A5AF8),
        title: 'Story completed!',
        subtitle: 'Your child finished their adventure. Tap to view their moral journey.',
        action: TextButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MoralDashboardScreen(sessionId: sessionId),
            ),
          ),
          icon: const Icon(Icons.insights, color: Color(0xFF7A5AF8)),
          label: const Text('View Story Report', style: TextStyle(color: Color(0xFF7A5AF8))),
        ),
      );
    }

    if (status == 'error') {
      return _StatusCard(
        icon: Icons.error_outline,
        iconColor: Colors.red,
        title: 'Generation failed',
        subtitle: 'Something went wrong. Try saving and generating again.',
      );
    }

    return const SizedBox.shrink();
  }

  InputDecoration _inputDecoration({String? hint}) => InputDecoration(
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );
}

// ── Reusable subwidgets ───────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF2D1B69)),
      );
}

class _StatusCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? action;

  const _StatusCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: iconColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.black54, height: 1.4)),
                if (action != null) ...[const SizedBox(height: 8), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
