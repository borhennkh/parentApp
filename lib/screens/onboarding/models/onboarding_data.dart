/// Data model for onboarding screens
/// Centralizes all content in one place for easy maintenance

class OnboardingScreenData {
  final int pageNumber;
  final OnboardingScreenType type;
  final String? title;
  final String? subtitle;
  final String? imagePath;
  final List<String>? bulletPoints;
  final String? question;
  final String? questionSubtitle;
  final String? responseKey;
  final List<SelectionOption>? options;

  OnboardingScreenData({
    required this.pageNumber,
    required this.type,
    this.title,
    this.subtitle,
    this.imagePath,
    this.bulletPoints,
    this.question,
    this.questionSubtitle,
    this.responseKey,
    this.options,
  });
}

enum OnboardingScreenType {
  info,
  selection,
}

class SelectionOption {
  final dynamic value;
  final String title;
  final String description;

  SelectionOption({
    required this.value,
    required this.title,
    required this.description,
  });
}

/// All onboarding screens configuration (excluding page 1 and 10 which are unique)
class OnboardingData {
  static final List<OnboardingScreenData> screens = [
    // Page 2: Info Screen
    OnboardingScreenData(
      pageNumber: 2,
      type: OnboardingScreenType.info,
      imagePath: 'assets/icons/unboardingscreen2.svg',
      title: 'Let\'s turn screen time into growth time',
      subtitle:
          'Your personalized plan will help your child build better habits every day.',
      bulletPoints: [
        'Set healthy screen limits',
        'Encourage reading & creativity',
        'Track progress in real time',
      ],
    ),

    // Page 3: Selection Screen
    OnboardingScreenData(
      pageNumber: 3,
      type: OnboardingScreenType.selection,
      question: 'About how much time does your child spend on screens daily?',
      questionSubtitle: 'This helps us personalize your balance plan.',
      responseKey: 'screen_time_estimate',
      options: [
        SelectionOption(
          value: 'under_1h',
          title: 'Less than 1 hour',
          description:
              'That\'s a great start 👏\nWe\'ll help you maintain healthy habits and keep the balance strong.',
        ),
        SelectionOption(
          value: '1_2h',
          title: '1–2 hours',
          description:
              'That\'s within a healthy range.\nSmartScreens will help you make sure this time stays productive and balanced.',
        ),
        SelectionOption(
          value: '3_4h',
          title: '3–4 hours',
          description:
              'Thanks for sharing.\nWe can help you gradually reduce screen time while building healthier daily routines.',
        ),
        SelectionOption(
          value: '5_plus',
          title: '5+ hours',
          description:
              'No worries — you\'re not alone.\nTogether, we\'ll create a simple plan to reduce screen time step by step.',
        ),
        SelectionOption(
          value: 'unknown',
          title: 'I\'m not sure',
          description:
              'That\'s okay 👍\nSmartScreens will automatically track screen time and show you clear insights.',
        ),
      ],
    ),

    // Page 4: Info Screen
    OnboardingScreenData(
      pageNumber: 4,
      type: OnboardingScreenType.info,
      imagePath: 'assets/icons/unboardingscreen4.png',
      title: 'Clear insights. Zero guesswork.',
      subtitle:
          'SmartScreens automatically tracks screen time and app usage — so you always know what\'s really happening.',
      bulletPoints: [
        'Daily screen time reports',
        'Most-used apps overview',
        'Weekly progress insights',
      ],
    ),

    // Page 5: Selection Screen
    OnboardingScreenData(
      pageNumber: 5,
      type: OnboardingScreenType.selection,
      question: 'Would you like an easy way to pause distractions?',
      responseKey: 'focus_mode_preference',
      options: [
        SelectionOption(
          value: true,
          title: 'Yes',
          description:
              'SmartScreens lets you pause selected apps instantly — perfect for homework time, family dinners, or bedtime.',
        ),
        SelectionOption(
          value: false,
          title: 'No',
          description:
              'No problem 👍\nYou can always enable focus mode later if you ever need it.',
        ),
      ],
    ),

    // Page 6: Info Screen
    OnboardingScreenData(
      pageNumber: 6,
      type: OnboardingScreenType.info,
      imagePath: 'assets/icons/unboardingscreen6.png',
      title: 'Limit distractions in one tap',
      subtitle:
          'Give your child the space to focus on what really matters — school, rest, or family time.',
      bulletPoints: [
        'Pause selected apps instantly',
        'Create distraction-free moments',
        'Turn focus mode on or off anytime',
      ],
    ),

    // Page 7: Selection Screen
    OnboardingScreenData(
      pageNumber: 7,
      type: OnboardingScreenType.selection,
      question: 'Does your child struggle when screen time ends?',
      questionSubtitle:
          'For example, difficulty stopping, mood changes, or resistance when it\'s time for a break.',
      responseKey: 'transition_difficulty',
      options: [
        SelectionOption(
          value: true,
          title: 'Yes',
          description:
              'That\'s completely normal.\nSmartScreens helps create smoother transitions and healthier screen boundaries.',
        ),
        SelectionOption(
          value: false,
          title: 'No',
          description:
              'That\'s great 👍\nSmartScreens will help maintain that healthy balance over time.',
        ),
      ],
    ),

    // Page 8: Info Screen
    OnboardingScreenData(
      pageNumber: 8,
      type: OnboardingScreenType.info,
      imagePath: 'assets/icons/unboardingscreen8.png',
      title: 'Stay aware of what matters most.',
      subtitle:
          'SmartScreens helps you stay informed about your child\'s digital activity while keeping balance and privacy in mind.',
      bulletPoints: [
        'Clear activity insights',
        'Smart focus controls',
        'Designed to support families',
      ],
    ),

    // Page 9: Selection Screen
    OnboardingScreenData(
      pageNumber: 9,
      type: OnboardingScreenType.selection,
      question: 'Would you like to stay connected when you\'re apart?',
      questionSubtitle: 'For example, during school hours, activities, or outings.',
      responseKey: 'location_feature_preference',
      options: [
        SelectionOption(
          value: true,
          title: 'Yes',
          description:
              'SmartScreens can share your child\'s location when needed — giving you peace of mind while respecting privacy.',
        ),
        SelectionOption(
          value: false,
          title: 'No',
          description:
              'That\'s perfectly fine 👍  \nYou can enable location features anytime if your needs change.',
        ),
      ],
    ),
  ];

  /// Get screen data by page number
  static OnboardingScreenData? getScreenData(int pageNumber) {
    try {
      return screens.firstWhere((screen) => screen.pageNumber == pageNumber);
    } catch (e) {
      return null;
    }
  }
}
