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


// ─── Tier 2 / Tier 3 additions — derived from the new gamification endpoints.

class LevelUnlock {
  final int level;
  final String title;
  final String emoji;
  const LevelUnlock({required this.level, required this.title, required this.emoji});

  factory LevelUnlock.fromJson(Map<String, dynamic> j) => LevelUnlock(
        level: (j['level'] ?? 0) as int,
        title: (j['title'] ?? '') as String,
        emoji: (j['emoji'] ?? '⭐') as String,
      );
}

class ChildLevelInfo {
  final int level;
  final String title;
  final String emoji;
  final int lifetimeStars;
  final int starsIntoLevel;
  final int starsToNextLevel;
  final List<LevelUnlock> unlocks;

  const ChildLevelInfo({
    required this.level,
    required this.title,
    required this.emoji,
    required this.lifetimeStars,
    required this.starsIntoLevel,
    required this.starsToNextLevel,
    required this.unlocks,
  });

  factory ChildLevelInfo.empty() => const ChildLevelInfo(
        level: 0, title: 'Sprout', emoji: '🌱',
        lifetimeStars: 0, starsIntoLevel: 0, starsToNextLevel: 10,
        unlocks: <LevelUnlock>[],
      );

  factory ChildLevelInfo.fromJson(Map<String, dynamic> j) => ChildLevelInfo(
        level: (j['level'] ?? 0) as int,
        title: (j['title'] ?? 'Sprout') as String,
        emoji: (j['emoji'] ?? '🌱') as String,
        lifetimeStars: (j['lifetime_stars'] ?? 0) as int,
        starsIntoLevel: (j['stars_into_level'] ?? 0) as int,
        starsToNextLevel: (j['stars_to_next_level'] ?? 0) as int,
        unlocks: ((j['unlocks'] as List?) ?? const [])
            .map((e) => LevelUnlock.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class AchievementBadge {
  final String key;
  final String title;
  final String emoji;
  final String description;
  final bool unlocked;
  final DateTime? unlockedAt;

  const AchievementBadge({
    required this.key,
    required this.title,
    required this.emoji,
    required this.description,
    required this.unlocked,
    this.unlockedAt,
  });

  factory AchievementBadge.fromJson(Map<String, dynamic> j) => AchievementBadge(
        key: (j['key'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        emoji: (j['emoji'] ?? '🏅') as String,
        description: (j['description'] ?? '') as String,
        unlocked: j['unlocked'] == true,
        unlockedAt: j['unlocked_at'] != null
            ? DateTime.tryParse(j['unlocked_at'] as String)
            : null,
      );
}

class CustomTaskItem {
  final String id;
  final String name;
  final String description;
  final String emoji;
  final int rewardStars;
  final int rewardGems;
  final String frequency; // DAILY | WEEKLY | ONE_TIME
  final bool active;
  final bool canClaimNow;

  const CustomTaskItem({
    required this.id,
    required this.name,
    required this.description,
    required this.emoji,
    required this.rewardStars,
    required this.rewardGems,
    required this.frequency,
    required this.active,
    required this.canClaimNow,
  });

  factory CustomTaskItem.fromJson(Map<String, dynamic> j) => CustomTaskItem(
        id: (j['id'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        emoji: (j['emoji'] ?? '✅') as String,
        rewardStars: (j['reward_stars'] ?? 0) as int,
        rewardGems: (j['reward_gems'] ?? 0) as int,
        frequency: (j['frequency'] ?? 'DAILY') as String,
        active: j['active'] == true,
        canClaimNow: j['can_claim_now'] == true,
      );
}

class WeeklySummary {
  final String? weekStart;
  final int starsEarned;
  final int starsSpent;
  final int gemsEarned;
  final int bondTokensEarned;
  final int activitiesTotal;
  final Map<String, int> activitiesByType;
  final int kudosSent;
  final int coAdventuresVerified;
  final int vaultsCompleted;
  final int achievementsUnlocked;
  final int questsCompleted;
  final String? bestStreakType;
  final int bestStreakCount;
  final Map<String, dynamic>? activeVault;

  const WeeklySummary({
    required this.weekStart,
    required this.starsEarned,
    required this.starsSpent,
    required this.gemsEarned,
    required this.bondTokensEarned,
    required this.activitiesTotal,
    required this.activitiesByType,
    required this.kudosSent,
    required this.coAdventuresVerified,
    required this.vaultsCompleted,
    required this.achievementsUnlocked,
    required this.questsCompleted,
    required this.bestStreakType,
    required this.bestStreakCount,
    required this.activeVault,
  });

  factory WeeklySummary.empty() => const WeeklySummary(
        weekStart: null,
        starsEarned: 0, starsSpent: 0, gemsEarned: 0, bondTokensEarned: 0,
        activitiesTotal: 0, activitiesByType: <String, int>{},
        kudosSent: 0, coAdventuresVerified: 0, vaultsCompleted: 0,
        achievementsUnlocked: 0, questsCompleted: 0,
        bestStreakType: null, bestStreakCount: 0, activeVault: null,
      );

  factory WeeklySummary.fromJson(Map<String, dynamic> j) {
    final cur = (j['currency'] as Map?) ?? const {};
    final act = (j['activities'] as Map?) ?? const {};
    final eng = (j['engagement'] as Map?) ?? const {};
    final best = j['best_streak'] as Map?;
    final byType = Map<String, dynamic>.from((act['by_type'] as Map?) ?? const {});
    return WeeklySummary(
      weekStart: j['week_start'] as String?,
      starsEarned: (cur['stars_earned'] ?? 0) as int,
      starsSpent: (cur['stars_spent'] ?? 0) as int,
      gemsEarned: (cur['gems_earned'] ?? 0) as int,
      bondTokensEarned: (cur['bond_tokens_earned'] ?? 0) as int,
      activitiesTotal: (act['total'] ?? 0) as int,
      activitiesByType: byType.map((k, v) => MapEntry(k, (v ?? 0) as int)),
      kudosSent: (eng['kudos_sent'] ?? 0) as int,
      coAdventuresVerified: (eng['co_adventures_verified'] ?? 0) as int,
      vaultsCompleted: (eng['vaults_completed'] ?? 0) as int,
      achievementsUnlocked: (eng['achievements_unlocked'] ?? 0) as int,
      questsCompleted: (eng['quests_completed'] ?? 0) as int,
      bestStreakType: best?['type'] as String?,
      bestStreakCount: (best?['count'] ?? 0) as int,
      activeVault: j['active_vault'] is Map
          ? Map<String, dynamic>.from(j['active_vault'] as Map)
          : null,
    );
  }
}
