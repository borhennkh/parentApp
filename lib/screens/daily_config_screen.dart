import 'dart:async';
import 'dart:math';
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

class _DailyConfigScreenState extends State<DailyConfigScreen>
    with TickerProviderStateMixin {
  final StoryAiService _service = StoryAiService();
  final _rng = Random();

  Map<String, dynamic>? _configOptions;
  bool _loadingOptions = true;

  Map<String, dynamic>? _selectedWorld;
  Map<String, dynamic>? _selectedTone;
  List<Map<String, dynamic>> _selectedCharacters = [];
  Map<String, dynamic>? _selectedValue;
  String _selectedMood = 'Adventurous & Exciting';
  int _characterCount = 3;
  String _ageGroup = '7-9';

  bool _customMode = false;
  Map<String, dynamic>? _latestSession;
  bool _loadingSession = true;
  bool _isSaving = false;
  bool _justGenerated = false;
  String? _errorMessage;
  Timer? _errorTimer;

  late final AnimationController _shuffleCtrl;
  late final AnimationController _pulseCtrl;
  late final Animation<double> _shuffleRotation;
  late final Animation<double> _pulseAnim;

  static const _ageGroups = ['4-6', '7-9', '10-12'];
  static const _purple    = Color(0xFF7A5AF8);
  static const _deepPurple = Color(0xFF5E548E);
  static const _darkTitle = Color(0xFF2D1B69);
  static const _bgColor   = Color(0xFFF6F5FA);
  static const _border    = Color(0xFFE8E6F0);
  static const _muted     = Color(0xFF9893B4);

  List<dynamic> get _worlds     => (_configOptions?['worlds']     as List?) ?? [];
  List<dynamic> get _tones      => (_configOptions?['tones']      as List?) ?? [];
  List<dynamic> get _values     => (_configOptions?['values']     as List?) ?? [];
  List<dynamic> get _characters => (_configOptions?['characters'] as List?) ?? [];
  List<dynamic> get _moods      => (_configOptions?['moods']      as List?) ?? [];

  @override
  void initState() {
    super.initState();
    _shuffleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shuffleRotation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shuffleCtrl, curve: Curves.easeOutBack),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _loadOptions();
    _loadLatestSession();
  }

  @override
  void dispose() {
    _shuffleCtrl.dispose();
    _pulseCtrl.dispose();
    _errorTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    final opts = await _service.fetchConfigOptions();
    if (!mounted) return;
    setState(() {
      _configOptions = opts;
      _loadingOptions = false;
    });
    if (opts != null) _shuffleAll();
  }

  Future<void> _loadLatestSession() async {
    final session = await _service.getLatestSession(widget.childId);
    if (mounted) {
      setState(() {
        _latestSession = session;
        _loadingSession = false;
      });
    }
  }

  void _shuffleAll() {
    if (_worlds.isEmpty) return;
    _shuffleCtrl.forward(from: 0);
    final world = _worlds[_rng.nextInt(_worlds.length)] as Map<String, dynamic>;
    final tone  = _tones.isNotEmpty  ? _tones[_rng.nextInt(_tones.length)]   as Map<String, dynamic> : null;
    final value = _values.isNotEmpty ? _values[_rng.nextInt(_values.length)]  as Map<String, dynamic> : null;
    final mood  = _moods.isNotEmpty  ? _moods[_rng.nextInt(_moods.length)]   as String : 'Adventurous & Exciting';

    final worldName = world['name'] as String;
    final suggested = _characters
        .where((c) => ((c as Map)['compatible_worlds'] as List?)?.contains(worldName) == true)
        .toList()..shuffle(_rng);
    final others = _characters.where((c) => !suggested.contains(c)).toList()..shuffle(_rng);
    final picked = [...suggested, ...others].take(2).map((c) => c as Map<String, dynamic>).toList();

    setState(() {
      _selectedWorld      = world;
      _selectedTone       = tone;
      _selectedValue      = value;
      _selectedMood       = mood;
      _selectedCharacters = picked;
    });
  }

  void _showError(String msg) {
    _errorTimer?.cancel();
    setState(() => _errorMessage = msg);
    _errorTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _errorMessage = null);
    });
  }

  bool get _canSave =>
      _selectedWorld != null &&
      _selectedTone  != null &&
      _selectedValue != null &&
      _selectedCharacters.isNotEmpty;

  Future<void> _saveAndGenerate() async {
    if (!_canSave || _isSaving) return;
    setState(() { _isSaving = true; _errorMessage = null; });

    final config = await _service.createDailyConfig(
      parentId:           widget.parentId,
      childId:            widget.childId,
      storyWorld:         _selectedWorld!['name']  as String,
      narrativeTone:      _selectedTone!['name']   as String,
      selectedCharacters: _selectedCharacters.map((c) => c['name'] as String).toList(),
      valueFocus:         _selectedValue!['name']  as String,
      storyMood:          _selectedMood,
      characterCount:     _characterCount,
      ageGroup:           _ageGroup,
    );

    if (config == null) {
      setState(() => _isSaving = false);
      _showError('Could not save configuration. Check your connection.');
      return;
    }

    final session = await _service.createSession(
      configId:           config['id'],
      childId:            widget.childId,
      storyWorld:         _selectedWorld!['name']  as String,
      narrativeTone:      _selectedTone!['name']   as String,
      selectedCharacters: _selectedCharacters.map((c) => c['name'] as String).toList(),
      valueFocus:         _selectedValue!['name']  as String,
      storyMood:          _selectedMood,
      characterCount:     _characterCount,
      ageGroup:           _ageGroup,
    );

    if (!mounted) return;
    setState(() {
      _isSaving       = false;
      _justGenerated  = true;
      _latestSession  = session != null
          ? {'session_id': session['session_id'], 'status': 'generating'}
          : null;
    });
    if (session == null) {
      _showError('Config saved, but story generation failed to start.');
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: _buildAppBar(),
      body: _loadingOptions
          ? _buildLoadingState()
          : _configOptions == null
              ? _buildErrorState()
              : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
        backgroundColor: _bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: _darkTitle,
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Story of the Day',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _darkTitle,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      );

  Widget _buildLoadingState() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: _purple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Center(
                child: CircularProgressIndicator(color: _purple, strokeWidth: 2.5),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Loading story options…',
                style: TextStyle(color: _muted, fontSize: 14)),
          ],
        ),
      );

  Widget _buildErrorState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.wifi_off_rounded, size: 34, color: Colors.red),
              ),
              const SizedBox(height: 20),
              const Text('Could not load story options',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _darkTitle)),
              const SizedBox(height: 8),
              const Text('Check your connection and try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: _muted)),
            ],
          ),
        ),
      );

  Widget _buildBody() => Column(
        children: [
          if (!_loadingSession)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _buildSessionCard(),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _buildModeToggle(),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, anim) =>
                  FadeTransition(opacity: anim, child: child),
              child: _customMode ? _buildCustomMode() : _buildQuickMode(),
            ),
          ),
        ],
      );

  // ── Mode toggle ───────────────────────────────────────────────────────────

  Widget _buildModeToggle() => Container(
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        padding: const EdgeInsets.all(4),
        child: Row(children: [
          _modeTab('Quick',  !_customMode, Icons.auto_awesome_rounded),
          _modeTab('Custom',  _customMode, Icons.tune_rounded),
        ]),
      );

  Widget _modeTab(String label, bool active, IconData icon) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _customMode = label == 'Custom'),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: active ? _purple : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: active
                  ? [BoxShadow(
                      color: _purple.withOpacity(0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2))]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 14,
                    color: active ? Colors.white : _muted),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: active ? Colors.white : _muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  // ── QUICK MODE ────────────────────────────────────────────────────────────

  Widget _buildQuickMode() => ListView(
        key: const ValueKey('quick'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Quick Setup',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _darkTitle)),
                    SizedBox(height: 2),
                    Text('Tap any card to change it',
                        style: TextStyle(fontSize: 12, color: _muted)),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: _shuffleRotation,
                builder: (_, child) => Transform.rotate(
                  angle: _shuffleRotation.value * 2 * pi,
                  child: child,
                ),
                child: Material(
                  color: _purple.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _shuffleAll,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.shuffle_rounded, color: _purple, size: 20),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _DimensionCard(
            label: 'Story World',
            emoji: _selectedWorld?['icon_emoji'] ?? '🌍',
            value: _selectedWorld?['name'] ?? '—',
            hint: _selectedWorld?['description'] as String?,
            onTap: () => _showPickerSheet(
              title: 'Story World',
              icon: Icons.public_rounded,
              child: _buildWorldGrid(),
            ),
          ),
          _DimensionCard(
            label: 'Narrative Tone',
            emoji: _selectedTone?['icon_emoji'] ?? '📖',
            value: _selectedTone?['name'] ?? '—',
            onTap: () => _showPickerSheet(
              title: 'Narrative Tone',
              icon: Icons.auto_fix_high_rounded,
              child: _buildToneGrid(),
            ),
          ),
          _DimensionCard(
            label: 'Characters',
            emoji: _selectedCharacters.isNotEmpty
                ? (_selectedCharacters.first['icon_emoji'] ?? '🧙')
                : '🧙',
            value: _selectedCharacters.isEmpty
                ? '—'
                : _selectedCharacters.map((c) => c['name']).join(' & '),
            onTap: () => _showPickerSheet(
              title: 'Characters',
              icon: Icons.people_outline_rounded,
              child: _buildCharacterGrid(),
            ),
          ),
          _DimensionCard(
            label: 'Value to Teach',
            emoji: '💡',
            value: _selectedValue?['name'] ?? '—',
            hint: _selectedValue?['category'] != null
                ? _capitalize(_selectedValue!['category'] as String)
                : null,
            onTap: () => _showPickerSheet(
              title: 'Value to Teach',
              icon: Icons.lightbulb_outline_rounded,
              child: _buildValueGrid(),
            ),
          ),
          _DimensionCard(
            label: 'Story Mood',
            emoji: _moodEmoji(_selectedMood),
            value: _selectedMood,
            onTap: () => _showPickerSheet(
              title: 'Story Mood',
              icon: Icons.mood_rounded,
              child: _buildMoodRow(),
            ),
          ),
          const SizedBox(height: 4),
          _buildSettingsRow(),
          const SizedBox(height: 20),
          _buildErrorBanner(),
          _buildGenerateButton(),
        ],
      );

  // ── CUSTOM MODE ───────────────────────────────────────────────────────────

  Widget _buildCustomMode() => ListView(
        key: const ValueKey('custom'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _SectionHeader('Story World', Icons.public_rounded, count: _worlds.length),
          const SizedBox(height: 10),
          _buildWorldGrid(),
          const SizedBox(height: 22),

          _SectionHeader('Narrative Tone', Icons.auto_fix_high_rounded, count: _tones.length),
          const SizedBox(height: 10),
          _buildToneGrid(),
          const SizedBox(height: 22),

          _SectionHeader(
            'Characters',
            Icons.people_outline_rounded,
            count: _selectedCharacters.length,
            subtitle: _selectedWorld != null ? 'for ${_selectedWorld!['name']}' : null,
          ),
          const SizedBox(height: 10),
          _buildCharacterGrid(),
          const SizedBox(height: 22),

          _SectionHeader('Value to Teach', Icons.lightbulb_outline_rounded),
          const SizedBox(height: 10),
          _buildValueGrid(),
          const SizedBox(height: 22),

          _SectionHeader('Story Mood', Icons.mood_rounded),
          const SizedBox(height: 10),
          _buildMoodRow(),
          const SizedBox(height: 22),

          _buildSettingsRow(),
          const SizedBox(height: 20),
          _buildErrorBanner(),
          _buildGenerateButton(),
        ],
      );

  // ── World grid (3-col) ────────────────────────────────────────────────────

  Widget _buildWorldGrid() {
    final worlds = _worlds;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.0,
      ),
      itemCount: worlds.length,
      itemBuilder: (_, i) {
        final world    = worlds[i] as Map<String, dynamic>;
        final selected = _selectedWorld?['name'] == world['name'];
        return GestureDetector(
          onTap: () => setState(() {
            _selectedWorld = world;
            _refreshSuggestedCharacters(world['name'] as String);
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected ? _purple : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? _purple : _border),
              boxShadow: selected
                  ? [BoxShadow(color: _purple.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))]
                  : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(world['icon_emoji'] ?? '🌍',
                    style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    world['name'],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : _darkTitle,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _refreshSuggestedCharacters(String worldName) {
    final suggested = _characters
        .where((c) => ((c as Map)['compatible_worlds'] as List?)?.contains(worldName) == true)
        .toList();
    final stillSelected = List<Map<String, dynamic>>.from(_selectedCharacters);
    if (stillSelected.length < 2 && suggested.isNotEmpty) {
      final toAdd = suggested
          .where((c) => !stillSelected.any((s) => s['name'] == (c as Map)['name']))
          .take(2 - stillSelected.length)
          .map((c) => c as Map<String, dynamic>)
          .toList();
      setState(() => _selectedCharacters = [...stillSelected, ...toAdd]);
    }
  }

  // ── Tone chips ────────────────────────────────────────────────────────────

  Widget _buildToneGrid() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _tones.map((t) {
          final tone     = t as Map<String, dynamic>;
          final selected = _selectedTone?['name'] == tone['name'];
          return GestureDetector(
            onTap: () => setState(() => _selectedTone = tone),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? _purple : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: selected ? _purple : _border),
                boxShadow: selected
                    ? [BoxShadow(color: _purple.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3))]
                    : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 1))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tone['icon_emoji'] ?? '', style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 6),
                  Text(tone['name'],
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : _darkTitle)),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.check_rounded,
                        size: 13, color: Colors.white.withOpacity(0.9)),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      );

  // ── Character chips ───────────────────────────────────────────────────────

  Widget _buildCharacterGrid() {
    final worldName = _selectedWorld?['name'] as String?;
    final suggested = worldName == null
        ? <dynamic>[]
        : _characters
            .where((c) => ((c as Map)['compatible_worlds'] as List?)?.contains(worldName) == true)
            .toList();
    final others = _characters.where((c) => !suggested.contains(c)).toList();

    Widget chip(Map<String, dynamic> c) {
      final sel = _selectedCharacters.any((s) => s['name'] == c['name']);
      return GestureDetector(
        onTap: () => setState(() {
          if (sel) {
            _selectedCharacters =
                _selectedCharacters.where((s) => s['name'] != c['name']).toList();
          } else {
            _selectedCharacters = [..._selectedCharacters, c];
          }
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: sel ? _purple.withOpacity(0.1) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: sel ? _purple : _border, width: sel ? 1.5 : 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(c['icon_emoji'] ?? '', style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 5),
              Text(c['name'],
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: sel ? _purple : _darkTitle)),
              if (sel) ...[
                const SizedBox(width: 4),
                const Icon(Icons.check_circle_rounded, size: 14, color: _purple),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (suggested.isNotEmpty) ...[
          Row(children: [
            Container(
                width: 6,
                height: 6,
                decoration:
                    const BoxDecoration(color: _purple, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('Suggested for ${_selectedWorld!['name']}',
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600, color: _purple)),
          ]),
          const SizedBox(height: 8),
          Wrap(
              spacing: 6,
              runSpacing: 6,
              children: suggested
                  .map((c) => chip(c as Map<String, dynamic>))
                  .toList()),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              const Expanded(child: Divider(color: _border, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('All characters',
                    style: TextStyle(
                        fontSize: 11,
                        color: _muted,
                        fontWeight: FontWeight.w500)),
              ),
              const Expanded(child: Divider(color: _border, height: 1)),
            ]),
          ),
        ],
        Wrap(
            spacing: 6,
            runSpacing: 6,
            children:
                others.map((c) => chip(c as Map<String, dynamic>)).toList()),
      ],
    );
  }

  // ── Value grid ────────────────────────────────────────────────────────────

  Widget _buildValueGrid() {
    final categories = <String, List<dynamic>>{};
    for (final v in _values) {
      final cat = (v as Map)['category'] as String? ?? 'other';
      (categories[cat] ??= []).add(v);
    }

    const catConfig = {
      'social':       ('Social',       Color(0xFF2EC4B6)),
      'character':    ('Character',    Color(0xFF7A5AF8)),
      'relationship': ('Relationship', Color(0xFFE08A00)),
      'growth':       ('Growth',       Color(0xFF3A9D57)),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: catConfig.entries.map((e) {
        final items = categories[e.key] ?? [];
        if (items.isEmpty) return const SizedBox.shrink();
        final (catLabel, catColor) = e.value;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: catColor, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(catLabel,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: catColor)),
              ]),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: items.map((v) {
                  final val = v as Map<String, dynamic>;
                  final sel = _selectedValue?['name'] == val['name'];
                  return GestureDetector(
                    onTap: () => setState(() => _selectedValue = val),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? catColor.withOpacity(0.12) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: sel ? catColor : _border,
                            width: sel ? 1.5 : 1.0),
                      ),
                      child: Text(val['name'],
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: sel ? catColor : _darkTitle)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ── Mood row ──────────────────────────────────────────────────────────────

  Widget _buildMoodRow() {
    const moodBg = {
      'Lighthearted & Funny':     Color(0xFFFFF8E1),
      'Warm & Cozy':              Color(0xFFFFECE0),
      'Epic & Grand':             Color(0xFFEDE9FF),
      'Mysterious & Suspenseful': Color(0xFFE8EAF6),
      'Adventurous & Exciting':   Color(0xFFE8F5E9),
      'Calm & Gentle':            Color(0xFFE3F2FD),
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _moods.map((m) {
          final mood     = m as String;
          final selected = _selectedMood == mood;
          final bg       = moodBg[mood] ?? const Color(0xFFF3F1FA);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selectedMood = mood),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? _purple : bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: selected ? _purple : Colors.transparent),
                  boxShadow: selected
                      ? [BoxShadow(
                          color: _purple.withOpacity(0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 3))]
                      : [],
                ),
                child: Row(
                  children: [
                    Text(_moodEmoji(mood),
                        style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(mood,
                        style: TextStyle(
                            color: selected ? Colors.white : _darkTitle,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Picker sheet ──────────────────────────────────────────────────────────

  void _showPickerSheet({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (sheetCtx) => Container(
        decoration: const BoxDecoration(
          color: _bgColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.92,
          builder: (_, ctrl) => Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFD1CFD9),
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                          color: _purple.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10)),
                      child: Icon(icon, size: 16, color: _purple),
                    ),
                    const SizedBox(width: 10),
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _darkTitle)),
                  ],
                ),
              ),
              const Divider(color: _border, height: 24),
              Expanded(
                child: SingleChildScrollView(
                  controller: ctrl,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: child,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    style: TextButton.styleFrom(
                      backgroundColor: _purple.withOpacity(0.08),
                      foregroundColor: _purple,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Done',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Session status card ───────────────────────────────────────────────────

  Widget _buildSessionCard() {
    if (_latestSession == null && !_justGenerated) {
      return _buildEmptySessionCard();
    }
    final status = _latestSession?['status'] as String? ?? 'generating';
    return switch (status) {
      'generating'                => _buildGeneratingCard(),
      'ready' || 'in_progress'   => _buildReadyCard(),
      'completed'                 => _buildCompletedCard(
          _latestSession!['session_id'] as String),
      'error'                     => _buildErrorSessionCard(),
      _                           => const SizedBox.shrink(),
    };
  }

  Widget _buildEmptySessionCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: const Row(
          children: [
            _StatusIcon(
                icon: Icons.auto_stories_outlined,
                color: Color(0xFFD1CFD9),
                bgColor: Color(0xFFF3F1FA)),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No story yet today',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _darkTitle)),
                  SizedBox(height: 2),
                  Text('Set up the settings below and tap Generate',
                      style: TextStyle(fontSize: 12, color: _muted)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildGeneratingCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_purple.withOpacity(0.12), _purple.withOpacity(0.04)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _purple.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            AnimatedBuilder(
              animation: _pulseAnim,
              builder: (_, child) =>
                  Transform.scale(scale: _pulseAnim.value, child: child),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _purple,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                        color: _purple.withOpacity(0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    size: 22, color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Generating your story…',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _darkTitle)),
                  SizedBox(height: 2),
                  Text('Magic in progress! Ready in a few minutes.',
                      style: TextStyle(fontSize: 12, color: _purple)),
                ],
              ),
            ),
            const _PulsingDots(),
          ],
        ),
      );

  Widget _buildReadyCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF3A9D57).withOpacity(0.1),
              const Color(0xFF3A9D57).withOpacity(0.03)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: const Color(0xFF3A9D57).withOpacity(0.28)),
        ),
        child: const Row(
          children: [
            _StatusIcon(
                icon: Icons.check_circle_rounded,
                color: Color(0xFF3A9D57),
                bgColor: Color(0xFFE8F5E9)),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Story is ready!',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _darkTitle)),
                  SizedBox(height: 2),
                  Text("Your child's adventure is waiting.",
                      style: TextStyle(fontSize: 12, color: Color(0xFF3A9D57))),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildCompletedCard(String sessionId) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _purple.withOpacity(0.1),
              _deepPurple.withOpacity(0.05)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _purple.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            const _StatusIcon(
                icon: Icons.menu_book_rounded,
                color: _purple,
                bgColor: Color(0xFFEDE9FF)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Adventure completed!',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _darkTitle)),
                  const SizedBox(height: 2),
                  const Text('See what your child learned today.',
                      style: TextStyle(fontSize: 12, color: _muted)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              MoralDashboardScreen(sessionId: sessionId)),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.insights_rounded,
                              size: 14, color: Colors.white),
                          SizedBox(width: 5),
                          Text('View Story Report',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildErrorSessionCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFE63946).withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: const Color(0xFFE63946).withOpacity(0.22)),
        ),
        child: const Row(
          children: [
            _StatusIcon(
                icon: Icons.error_outline_rounded,
                color: Color(0xFFE63946),
                bgColor: Color(0xFFFFEEEE)),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Generation failed',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _darkTitle)),
                  SizedBox(height: 2),
                  Text('Try saving your settings and generating again.',
                      style: TextStyle(
                          fontSize: 12, color: Color(0xFFE63946))),
                ],
              ),
            ),
          ],
        ),
      );

  // ── Settings row ──────────────────────────────────────────────────────────

  Widget _buildSettingsRow() => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Age Group',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _muted)),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: DropdownButton<String>(
                    value: _ageGroup,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(
                        fontSize: 14,
                        color: _darkTitle,
                        fontWeight: FontWeight.w600),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded,
                        color: _muted, size: 20),
                    items: _ageGroups
                        .map((a) => DropdownMenuItem(
                            value: a, child: Text('$a years')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _ageGroup = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text('Characters',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _muted)),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: _purple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('$_characterCount',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _purple)),
                  ),
                ]),
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: _purple,
                    inactiveTrackColor: _purple.withOpacity(0.15),
                    thumbColor: _purple,
                    overlayColor: _purple.withOpacity(0.1),
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: _characterCount.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    onChanged: (v) =>
                        setState(() => _characterCount = v.toInt()),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  // ── Error banner (replaces SnackBar) ─────────────────────────────────────

  Widget _buildErrorBanner() => AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        child: _errorMessage != null
            ? Container(
                key: ValueKey(_errorMessage),
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFFE63946).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: Color(0xFFE63946)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_errorMessage!,
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFE63946),
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(key: ValueKey('no-error')),
      );

  // ── Generate button (gradient, inline loader) ─────────────────────────────

  Widget _buildGenerateButton() {
    final enabled = _canSave && !_isSaving;
    return AnimatedOpacity(
      opacity: _isSaving || enabled ? 1.0 : 0.5,
      duration: const Duration(milliseconds: 200),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          gradient: (_isSaving || enabled)
              ? const LinearGradient(
                  colors: [Color(0xFF7A5AF8), Color(0xFF5E548E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: (_isSaving || enabled) ? null : const Color(0xFFD1CFD9),
          borderRadius: BorderRadius.circular(16),
          boxShadow: (_isSaving || enabled)
              ? [
                  const BoxShadow(
                      color: Color(0x507A5AF8),
                      blurRadius: 20,
                      offset: Offset(0, 8))
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled ? _saveAndGenerate : null,
            child: Center(
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_fix_high_rounded,
                            color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text('Generate Story',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.2)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _moodEmoji(String mood) => const {
        'Lighthearted & Funny':     '😄',
        'Warm & Cozy':              '🍵',
        'Epic & Grand':             '⚔️',
        'Mysterious & Suspenseful': '🔍',
        'Adventurous & Exciting':   '🚀',
        'Calm & Gentle':            '🌙',
      }[mood] ??
      '✨';

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

// ── _DimensionCard ─────────────────────────────────────────────────────────────

class _DimensionCard extends StatelessWidget {
  final String label;
  final String emoji;
  final String value;
  final String? hint;
  final VoidCallback onTap;

  const _DimensionCard({
    required this.label,
    required this.emoji,
    required this.value,
    this.hint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE8E6F0)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 10,
                  offset: Offset(0, 3))
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                    child: Text(emoji,
                        style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9893B4),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3)),
                    const SizedBox(height: 3),
                    Text(value,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2D1B69))),
                    if (hint != null) ...[
                      const SizedBox(height: 1),
                      Text(hint!,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF9893B4))),
                    ],
                  ],
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F1FA),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.edit_rounded,
                    size: 13, color: Color(0xFF9893B4)),
              ),
            ],
          ),
        ),
      );
}

// ── _SectionHeader ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  final int? count;
  final String? subtitle;

  const _SectionHeader(this.label, this.icon, {this.count, this.subtitle});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: const Color(0xFF7A5AF8).withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: const Color(0xFF7A5AF8)),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2D1B69))),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE9FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('$count',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7A5AF8))),
                  ),
                ],
              ]),
              if (subtitle != null)
                Text(subtitle!,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF9893B4))),
            ],
          ),
        ],
      );
}

// ── _StatusIcon ────────────────────────────────────────────────────────────────

class _StatusIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bgColor;

  const _StatusIcon({
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 22, color: color),
      );
}

// ── _PulsingDots ───────────────────────────────────────────────────────────────

class _PulsingDots extends StatefulWidget {
  const _PulsingDots();

  @override
  State<_PulsingDots> createState() => _PulsingDotsState();
}

class _PulsingDotsState extends State<_PulsingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay   = i / 3.0;
            final shifted = (_ctrl.value - delay) % 1.0;
            final opacity = (sin(shifted * pi)).clamp(0.2, 1.0);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFF7A5AF8).withOpacity(opacity),
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      );
}
