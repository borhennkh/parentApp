import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class OnboardingPage1 extends StatefulWidget {
  final VoidCallback onNext;
  final Function(String key, dynamic value) onUpdateResponse;
  final Map<String, dynamic> currentResponses;

  const OnboardingPage1({
    super.key,
    required this.onNext,
    required this.onUpdateResponse,
    required this.currentResponses,
  });

  @override
  State<OnboardingPage1> createState() => _OnboardingPage1State();
}

class _OnboardingPage1State extends State<OnboardingPage1> {
  final List<String> selectedGoals = [];

  final List<Map<String, String>> goals = [
    {
      'key': 'screen_time',
      'icon': 'assets/icons/screentime2.svg',
      'text': 'Reduce screen time',
    },
    {
      'key': 'reading',
      'icon': 'assets/icons/reading2.svg',
      'text': 'Improve focus on studies',
    },
    {
      'key': 'drawing',
      'icon': 'assets/icons/drawing2.svg',
      'text': 'Boost creativity',
    },
    {
      'key': 'sport',
      'icon': 'assets/icons/sport2.svg',
      'text': 'Promote healthy habits',
    },
    {
      'key': 'focus',
      'icon': 'assets/icons/focus2.svg',
      'text': 'Improve focus & discipline',
    },
    {
      'key': 'safe',
      'icon': 'assets/icons/safe2.svg',
      'text': 'Keep my child safe',
    },
  ];

  @override
  void initState() {
    super.initState();
    // Load existing responses if any
    if (widget.currentResponses.containsKey('goals')) {
      selectedGoals.addAll(List<String>.from(widget.currentResponses['goals']));
    }
  }

  void _toggleGoal(String key) {
    setState(() {
      if (selectedGoals.contains(key)) {
        selectedGoals.remove(key);
      } else {
        selectedGoals.add(key);
      }
      widget.onUpdateResponse('goals', selectedGoals);
    });
  }

  void _continue() {
    if (selectedGoals.isNotEmpty) {
      widget.onNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 4),
          // Title
          const Text(
            'What do you want to use\nSmartScreens for?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2D1B69),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          // Subtitle
          Text(
            'Choose everything that matters to you',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 12),

          // Grid of goals (non-scrollable, fits all 6 items)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.1,
            ),
            itemCount: goals.length,
            itemBuilder: (context, index) {
              final goal = goals[index];
              final isSelected = selectedGoals.contains(goal['key']);

              return GestureDetector(
                onTap: () => _toggleGoal(goal['key']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: Colors.white, // Always white background
                    borderRadius: BorderRadius.circular(20),
                    border: isSelected
                        ? Border.all(
                            color: const Color(0xFF6B4EFF),
                            width: 2,
                          )
                        : Border.all(
                            color: Colors.grey[300]!,
                            width: 1,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Checkbox indicator
                      Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF6B4EFF)
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: isSelected
                                ? null
                                : Border.all(
                                    color: Colors.grey[400]!,
                                    width: 2,
                                  ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 16,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Icon
                      SvgPicture.asset(
                        goal['icon']!,
                        width: 52,
                        height: 52,
                        placeholderBuilder: (context) => Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.image, color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Text
                      Text(
                        goal['text']!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const Spacer(),

          // Continue button
          Padding(
            padding: const EdgeInsets.only(bottom: 40, top: 8),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: selectedGoals.isEmpty ? null : _continue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6B4EFF),
                  disabledBackgroundColor: const Color(0xFFD1C4FF),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
