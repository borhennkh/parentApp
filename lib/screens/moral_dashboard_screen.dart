import 'package:flutter/material.dart';
import '../services/story_ai_service.dart';

// ── palette (aligned with ScreenTimeScreen / DeviceUsageScreen) ──────────────
const _kPurple    = Color(0xFF7A5AF8);
const _kDark      = Color(0xFF2D1B69);
const _kMuted     = Color(0xFF9893B4);
const _kBg        = Color(0xFFF6F5FA);
const _kAmber     = Color(0xFFED8936);
const _kTeal      = Color(0xFF14B8A6);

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

  // ─────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: _isLoading
          ? _buildLoading()
          : _error != null
              ? _buildError()
              : _buildContent(),
    );
  }

  // ── states ──────────────────────────────────────────────────────────────────

  Widget _buildLoading() => Stack(
        children: [
          _buildHeroBackground(),
          const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        ],
      );

  Widget _buildError() => Stack(
        children: [
          _buildHeroBackground(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _backButton(Colors.white),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 24,
                            offset: Offset(0, 8)),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: _kAmber.withAlpha(30),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                  Icons.cloud_off_rounded,
                                  color: _kAmber, size: 22),
                            ),
                            const SizedBox(width: 12),
                            const Text('No story yet',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: _kDark,
                                )),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(_error ?? '',
                            style: const TextStyle(
                                fontSize: 14, color: _kMuted, height: 1.5)),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _buildContent() {
    final ws = _worldState!;
    final moralLessons = List<String>.from(ws['moral_lessons'] ?? []);
    final childChoices = List<String>.from(ws['child_choices'] ?? []);
    final plotSoFar    = ws['plot_so_far'] as String? ?? '';
    final theme        = ws['theme'] as String? ?? '';
    final characters   = ws['characters'] as List<dynamic>? ?? [];

    return CustomScrollView(
      slivers: [
        _buildHero(theme, characters.length, childChoices.length,
            moralLessons.length),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate.fixed([
              if (plotSoFar.isNotEmpty) ...[
                _buildPlotCard(plotSoFar),
                const SizedBox(height: 16),
              ],
              if (moralLessons.isNotEmpty) ...[
                _buildLessonsCard(moralLessons),
                const SizedBox(height: 16),
              ],
              if (childChoices.isNotEmpty) ...[
                _buildChoicesTimeline(childChoices),
                const SizedBox(height: 16),
              ],
              if (characters.isNotEmpty) ...[
                _buildCharactersCard(characters),
                const SizedBox(height: 16),
              ],
              _buildClosingCard(childChoices.length, moralLessons.length),
            ]),
          ),
        ),
      ],
    );
  }

  // ── hero ────────────────────────────────────────────────────────────────────

  Widget _buildHeroBackground() => Container(
        height: 290,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      );

  SliverToBoxAdapter _buildHero(
    String theme,
    int charactersCount,
    int choicesCount,
    int lessonsCount,
  ) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 360, // gradient (290) + space for the floating stat strip below
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _buildHeroBackground(),
            // decorative blobs
            const Positioned(top: -40, right: -30, child: _Blob(size: 170, opacity: 0.08)),
            const Positioned(top: 130, left: -20, child: _Blob(size: 110, opacity: 0.06)),

            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _backButton(Colors.white),
                        const SizedBox(width: 14),
                        const Text(
                          'Story Report',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(28),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withAlpha(60)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome_rounded,
                              size: 12, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            theme.isNotEmpty
                                ? 'A ${_capitalize(theme)} Story'
                                : 'Story Complete',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Moral Journey',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.6,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'A reflection of what your child experienced today.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withAlpha(200),
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Stat strip overlapping the bottom of the hero
            Positioned(
              left: 20,
              right: 20,
              bottom: 0,
              child: _StatStrip(
                choices: choicesCount,
                lessons: lessonsCount,
                characters: charactersCount,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backButton(Color tint) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: tint == Colors.white
              ? Colors.white.withAlpha(28)
              : _kPurple.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.arrow_back_ios_new_rounded,
            size: 16, color: tint),
      ),
    );
  }

  // ── plot summary card ──────────────────────────────────────────────────────

  Widget _buildPlotCard(String plot) => _SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              icon: Icons.auto_stories_rounded,
              accent: _kPurple,
              eyebrow: 'WHAT HAPPENED',
              title: 'Story summary',
            ),
            const SizedBox(height: 14),
            Text(
              plot,
              style: const TextStyle(
                fontSize: 15,
                height: 1.6,
                color: _kDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );

  // ── moral lessons card ─────────────────────────────────────────────────────

  Widget _buildLessonsCard(List<String> lessons) => _SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              icon: Icons.psychology_alt_rounded,
              accent: _kAmber,
              eyebrow: 'KEY TAKEAWAYS',
              title: 'What the story taught',
            ),
            const SizedBox(height: 16),
            ...List.generate(lessons.length, (i) {
              return Padding(
                padding: EdgeInsets.only(
                    bottom: i == lessons.length - 1 ? 0 : 14),
                child: _LessonRow(index: i + 1, text: lessons[i]),
              );
            }),
          ],
        ),
      );

  // ── choices timeline ───────────────────────────────────────────────────────

  Widget _buildChoicesTimeline(List<String> choices) => _SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              icon: Icons.timeline_rounded,
              accent: _kPurple,
              eyebrow: 'BEAT BY BEAT',
              title: 'Choices your child made',
            ),
            const SizedBox(height: 16),
            ...List.generate(choices.length, (i) {
              final isLast = i == choices.length - 1;
              return _TimelineRow(
                  index: i + 1, text: choices[i], isLast: isLast);
            }),
          ],
        ),
      );

  // ── characters card ────────────────────────────────────────────────────────

  Widget _buildCharactersCard(List<dynamic> characters) => _SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              icon: Icons.diversity_3_rounded,
              accent: _kTeal,
              eyebrow: 'STORY CAST',
              title: 'Characters',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: characters.map<Widget>((c) {
                final name = (c is Map ? c['name'] as String? : '') ?? '';
                final species =
                    (c is Map ? c['species'] as String? : '') ?? '';
                return _CharacterChip(name: name, species: species);
              }).toList(),
            ),
          ],
        ),
      );

  // ── closing card ───────────────────────────────────────────────────────────

  Widget _buildClosingCard(int choices, int lessons) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8B6FF8), Color(0xFF5840D4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: _kPurple.withAlpha(70),
              blurRadius: 20,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(40),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.workspace_premium_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'A meaningful adventure',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$choices choice${choices == 1 ? '' : 's'} shaped the story\n'
                  '$lessons lesson${lessons == 1 ? '' : 's'} carried home.',
                  style: TextStyle(
                    color: Colors.white.withAlpha(220),
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── helpers ────────────────────────────────────────────────────────────────

  Widget _sectionHeader({
    required IconData icon,
    required Color accent,
    required String eyebrow,
    required String title,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withAlpha(30),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _kDark,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

// ── Subwidgets ────────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 18,
                offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: child,
      );
}

class _StatStrip extends StatelessWidget {
  final int choices;
  final int lessons;
  final int characters;

  const _StatStrip({
    required this.choices,
    required this.lessons,
    required this.characters,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14000000),
              blurRadius: 20,
              offset: Offset(0, 6)),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: _StatTile(
              icon: Icons.touch_app_rounded,
              accent: _kPurple,
              value: choices,
              label: 'Choices',
            ),
          ),
          _divider(),
          Expanded(
            child: _StatTile(
              icon: Icons.psychology_alt_rounded,
              accent: _kAmber,
              value: lessons,
              label: 'Lessons',
            ),
          ),
          _divider(),
          Expanded(
            child: _StatTile(
              icon: Icons.diversity_3_rounded,
              accent: _kTeal,
              value: characters,
              label: 'Characters',
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 36,
        color: const Color(0xFFE8E5F5),
      );
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final int value;
  final String label;

  const _StatTile({
    required this.icon,
    required this.accent,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: accent.withAlpha(28),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(height: 8),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: _kDark,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _kMuted,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _LessonRow extends StatelessWidget {
  final int index;
  final String text;

  const _LessonRow({required this.index, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: _kAmber.withAlpha(28),
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            '$index',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: _kAmber,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.55,
                color: _kDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final int index;
  final String text;
  final bool isLast;

  const _TimelineRow({
    required this.index,
    required this.text,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _kPurple, width: 2.5),
                ),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 6,
                  height: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _kPurple,
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: _kPurple.withAlpha(60),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                  top: 2, bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Beat $index',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: _kPurple,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      color: _kDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterChip extends StatelessWidget {
  final String name;
  final String species;

  const _CharacterChip({required this.name, required this.species});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
      decoration: BoxDecoration(
        color: _kTeal.withAlpha(18),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _kTeal.withAlpha(40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: _kTeal,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _kDark,
                  ),
                ),
                if (species.isNotEmpty)
                  TextSpan(
                    text: '  ·  $species',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _kMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final double opacity;

  const _Blob({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: opacity),
        ),
      );
}
