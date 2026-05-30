// Mirrors the Django gamification field names exactly.

class FamilyVault {
  final String id;
  final String description;
  final int targetBondTokens;
  final int currentBondTokens;
  final String status;
  final String realWorldReward;
  final int progressPct;

  FamilyVault({
    required this.id,
    required this.description,
    required this.targetBondTokens,
    required this.currentBondTokens,
    required this.status,
    required this.realWorldReward,
    required this.progressPct,
  });

  factory FamilyVault.fromJson(Map<String, dynamic> j) => FamilyVault(
        id: j['id'] as String,
        description: (j['description'] ?? '') as String,
        targetBondTokens: (j['target_bond_tokens'] ?? 0) as int,
        currentBondTokens: (j['current_bond_tokens'] ?? 0) as int,
        status: (j['status'] ?? 'ACTIVE') as String,
        realWorldReward: (j['real_world_reward'] ?? '') as String,
        progressPct: (j['progress_pct'] ?? 0) as int,
      );
}

class FamilyStreak {
  final String streakType;
  final int currentCount;
  final int longestCount;

  const FamilyStreak({required this.streakType, required this.currentCount, required this.longestCount});

  factory FamilyStreak.fromJson(Map<String, dynamic> j) => FamilyStreak(
        streakType: j['streak_type'] as String,
        currentCount: (j['current_count'] ?? 0) as int,
        longestCount: (j['longest_count'] ?? 0) as int,
      );
}

class CoAdventure {
  final String id;
  final String title;
  final String description;
  final String status;
  final int rewardStars;
  final int rewardGems;
  final DateTime? childCompletedAt;

  CoAdventure({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.rewardStars,
    required this.rewardGems,
    this.childCompletedAt,
  });

  factory CoAdventure.fromJson(Map<String, dynamic> j) => CoAdventure(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        status: (j['status'] ?? 'PENDING') as String,
        rewardStars: (j['reward_stars'] ?? 0) as int,
        rewardGems: (j['reward_gems'] ?? 0) as int,
        childCompletedAt: j['child_completed_at'] != null
            ? DateTime.tryParse(j['child_completed_at'] as String)
            : null,
      );
}

class SurpriseGift {
  final String id;
  final int stars;
  final String? itemKey;
  final String voiceNote;
  final String status;
  final DateTime createdAt;

  SurpriseGift({
    required this.id,
    required this.stars,
    this.itemKey,
    required this.voiceNote,
    required this.status,
    required this.createdAt,
  });

  factory SurpriseGift.fromJson(Map<String, dynamic> j) => SurpriseGift(
        id: j['id'] as String,
        stars: (j['stars'] ?? 0) as int,
        itemKey: j['item_key'] as String?,
        voiceNote: (j['voice_note'] ?? '') as String,
        status: (j['status'] ?? 'PENDING') as String,
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}

class ParentAvatar {
  final String id;
  final String animalKey;
  final String colorScheme;
  final List<dynamic> voiceClipIds;

  ParentAvatar({
    required this.id,
    required this.animalKey,
    required this.colorScheme,
    required this.voiceClipIds,
  });

  factory ParentAvatar.fromJson(Map<String, dynamic> j) => ParentAvatar(
        id: j['id'] as String,
        animalKey: (j['animal_key'] ?? 'WISE_OWL') as String,
        colorScheme: (j['color_scheme'] ?? 'warm_amber') as String,
        voiceClipIds: (j['voice_clip_ids'] as List?) ?? const [],
      );
}
