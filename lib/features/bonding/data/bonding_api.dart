// Bonding API for the parent app — hits the v2 gamification surface inside
// the Django monitoring service.

import 'package:dio/dio.dart';

import '../../../config/app_config.dart';
import '../models/bonding_models.dart';

class BondingApi {
  BondingApi() : _dio = Dio(BaseOptions(
          baseUrl: AppConfig.djangoBaseUrl.endsWith('/') ? AppConfig.djangoBaseUrl : '${AppConfig.djangoBaseUrl}/',
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
          contentType: Headers.jsonContentType,
          validateStatus: (s) => s != null && s < 500,
        ));

  final Dio _dio;

  Future<Map<String, dynamic>?> bondingConfig(
    String pairingId, {
    String? parentId,
    String? childId,
  }) async {
    final r = await _dio.get(
      'v2/gamification/core/pairing/$pairingId/bonding-config',
      queryParameters: {
        if (parentId != null) 'parent_id': parentId,
        if (childId != null) 'child_id': childId,
      },
    );
    if (r.statusCode == 200 && r.data is Map) {
      return Map<String, dynamic>.from(r.data as Map);
    }
    return null;
  }

  Future<void> enableBonding(String pairingId) async {
    await _dio.post('v2/gamification/core/pairing/$pairingId/enable-bonding');
  }

  // Vault --------------------------------------------------------------
  Future<FamilyVault?> vaultFor(String pairingId) async {
    final r = await _dio.get('v2/gamification/vault/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      return FamilyVault.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  Future<FamilyVault?> createVault({
    required String pairingId,
    required String description,
    required int target,
    required String reward,
  }) async {
    final r = await _dio.post('v2/gamification/vault', data: {
      'pairing_id': pairingId,
      'description': description,
      'target_bond_tokens': target,
      'real_world_reward': reward,
    });
    if (r.statusCode == 201 && r.data is Map) {
      return FamilyVault.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  Future<bool> confirmVault(String vaultId) async {
    final r = await _dio.post('v2/gamification/vault/$vaultId/confirm-reward');
    return r.statusCode == 200;
  }

  /// Set/update the active vault's reward, target and description in place
  /// (BondTokens are preserved). Creates one if none active.
  Future<FamilyVault?> configureVault({
    required String pairingId,
    required String description,
    required int target,
    required String reward,
  }) async {
    final r = await _dio.post('v2/gamification/vault/configure', data: {
      'pairing_id': pairingId,
      'description': description,
      'target_bond_tokens': target,
      'real_world_reward': reward,
    });
    if ((r.statusCode == 200 || r.statusCode == 201) && r.data is Map) {
      return FamilyVault.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }


  // Kudos -------------------------------------------------------------
  Future<bool> sendKudos({
    required String pairingId,
    required String senderId,
    required String recipientId,
    required String type,
    String? presetKey,
    String? message,
    String? mediaUrl,
  }) async {
    final r = await _dio.post('v2/gamification/kudos', data: {
      'pairing_id': pairingId,
      'sender_id': senderId,
      'sender_role': 'PARENT',
      'recipient_id': recipientId,
      'type': type,
      if (presetKey != null) 'preset_key': presetKey,
      if (message != null) 'message': message,
      if (mediaUrl != null) 'media_url': mediaUrl,
    });
    return r.statusCode == 201;
  }

  // Co-adventures -----------------------------------------------------
  Future<List<CoAdventure>> coAdventuresLog(String pairingId) async {
    final r = await _dio.get('v2/gamification/co-adventure/log/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => CoAdventure.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  Future<CoAdventure?> createCoAdventure({
    required String pairingId,
    required String title,
    required String description,
    int rewardStars = 0,
    int rewardGems = 0,
  }) async {
    final r = await _dio.post('v2/gamification/co-adventure', data: {
      'pairing_id': pairingId,
      'title': title,
      'description': description,
      'reward_stars': rewardStars,
      'reward_gems': rewardGems,
    });
    if (r.statusCode == 201 && r.data is Map) {
      return CoAdventure.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  Future<bool> verifyCoAdventure(String advId, {String? reactionClipId}) async {
    final r = await _dio.patch('v2/gamification/co-adventure/$advId/parent-verify',
        data: {if (reactionClipId != null) 'reaction_clip_id': reactionClipId});
    return r.statusCode == 200;
  }

  // Streaks -----------------------------------------------------------
  Future<List<FamilyStreak>> streaks(String pairingId) async {
    final r = await _dio.get('v2/gamification/streak/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => FamilyStreak.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  // Score (lifetime earned Stars / Gems) -----------------------------
  Future<Map<String, int>> score(String pairingId) async {
    final r = await _dio.get('v2/gamification/score/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      final m = Map<String, dynamic>.from(r.data as Map);
      return {
        'stars': (m['stars'] ?? 0) as int,
        'gems': (m['gems'] ?? 0) as int,
      };
    }
    return const {'stars': 0, 'gems': 0};
  }

  // Wallet (spendable balance = earned minus shop spends) ------------
  Future<Map<String, int>> wallet(String pairingId) async {
    final r = await _dio.get('v2/gamification/wallet/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      final m = Map<String, dynamic>.from(r.data as Map);
      return {
        'stars': (m['stars'] ?? 0) as int,
        'gems': (m['gems'] ?? 0) as int,
      };
    }
    return const {'stars': 0, 'gems': 0};
  }

  // Shop: prizes & requests ------------------------------------------
  Future<List<Map<String, dynamic>>> prizes(String pairingId) async {
    final r = await _dio.get('v2/gamification/prizes/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return const [];
  }

  Future<bool> createPrize({
    required String pairingId,
    required String name,
    required int gemCost,
    String description = '',
  }) async {
    final r = await _dio.post('v2/gamification/prizes', data: {
      'pairing_id': pairingId,
      'name': name,
      'gem_cost': gemCost,
      'description': description,
    });
    return r.statusCode == 201;
  }

  Future<void> deactivatePrize(String prizeId) async {
    await _dio.post('v2/gamification/prizes/$prizeId/deactivate');
  }

  Future<List<Map<String, dynamic>>> redemptions(String pairingId) async {
    final r = await _dio.get('v2/gamification/redemptions/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return const [];
  }

  Future<void> approveRedemption(String id) async =>
      _dio.post('v2/gamification/redemptions/$id/approve');
  Future<void> denyRedemption(String id) async =>
      _dio.post('v2/gamification/redemptions/$id/deny');

  Future<List<Map<String, dynamic>>> timePasses(String pairingId) async {
    final r = await _dio.get('v2/gamification/timepass/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return const [];
  }

  Future<void> approveTimePass(String id) async =>
      _dio.post('v2/gamification/timepass/$id/approve');
  Future<void> denyTimePass(String id) async =>
      _dio.post('v2/gamification/timepass/$id/deny');

  // ── Per-app approval-mode policy (HYBRID shop) ────────────────────────
  Future<List<Map<String, dynamic>>> timePassPolicies(String pairingId) async {
    final r = await _dio.get('v2/gamification/timepass/policy/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      final list = (r.data as Map)['policies'] as List? ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return const [];
  }

  /// Upsert a policy row. Pass `packageName: ''` to set the pairing-wide
  /// default. `mode` must be `'AUTO'` or `'ASK'`.
  Future<bool> setTimePassPolicy({
    required String pairingId,
    required String packageName,
    required String mode,
  }) async {
    final r = await _dio.post('v2/gamification/timepass/policy', data: {
      'pairing_id': pairingId,
      'package_name': packageName,
      'mode': mode,
    });
    return r.statusCode == 200 || r.statusCode == 201;
  }

  Future<bool> deleteTimePassPolicy(String policyId) async {
    final r = await _dio.delete('v2/gamification/timepass/policy/$policyId');
    return r.statusCode == 200 || r.statusCode == 204;
  }

  // Surprise ---------------------------------------------------------
  Future<bool> sendSurprise({
    required String pairingId,
    required String parentId,
    required String childId,
    required int stars,
    String voiceNote = '',
    String? itemKey,
  }) async {
    final r = await _dio.post('v2/gamification/surprise', data: {
      'pairing_id': pairingId,
      'parent_id': parentId,
      'child_id': childId,
      'stars': stars,
      'voice_note': voiceNote,
      if (itemKey != null) 'item_key': itemKey,
    });
    return r.statusCode == 201;
  }

  Future<List<SurpriseGift>> giftHistory(String pairingId) async {
    final r = await _dio.get('v2/gamification/surprise/history/$pairingId');
    if (r.statusCode == 200 && r.data is List) {
      return (r.data as List)
          .map((e) => SurpriseGift.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  // Avatar -----------------------------------------------------------
  Future<ParentAvatar?> avatar(String parentId) async {
    final r = await _dio.get('v2/gamification/avatar/$parentId');
    if (r.statusCode == 200 && r.data is Map) {
      return ParentAvatar.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  Future<ParentAvatar?> upsertAvatar({required String parentId, required String animalKey, required String colorScheme}) async {
    final r = await _dio.post('v2/gamification/avatar', data: {
      'parent_id': parentId,
      'animal_key': animalKey,
      'color_scheme': colorScheme,
    });
    if (r.statusCode == 200 && r.data is Map) {
      return ParentAvatar.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return null;
  }

  // ── Child level (Tier 2 / Phase F) ─────────────────────────────────────
  Future<ChildLevelInfo> childLevel(String pairingId) async {
    final r = await _dio.get('v2/gamification/level/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      return ChildLevelInfo.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return ChildLevelInfo.empty();
  }

  // ── Achievements (Tier 2 / Phase G) ────────────────────────────────────
  Future<List<AchievementBadge>> childAchievements(String pairingId) async {
    final r = await _dio.get('v2/gamification/achievements/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      final list = (r.data as Map)['achievements'] as List? ?? const [];
      return list
          .map((e) => AchievementBadge.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const <AchievementBadge>[];
  }

  // ── Custom tasks (Tier 3 / Phase M) — parent side CRUD ─────────────────
  Future<List<CustomTaskItem>> customTasks(String pairingId, {bool includeInactive = false}) async {
    final r = await _dio.get(
      'v2/gamification/custom-tasks/$pairingId',
      queryParameters: includeInactive ? {'include_inactive': 1} : null,
    );
    if (r.statusCode == 200 && r.data is Map) {
      final list = (r.data as Map)['tasks'] as List? ?? const [];
      return list
          .map((e) => CustomTaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const <CustomTaskItem>[];
  }

  Future<Map<String, dynamic>> createCustomTask({
    required String pairingId,
    required String name,
    int rewardStars = 5,
    int rewardGems = 0,
    String frequency = 'DAILY',
    String description = '',
    String emoji = '✅',
  }) async {
    final r = await _dio.post('v2/gamification/custom-tasks', data: {
      'pairing_id': pairingId,
      'name': name,
      'reward_stars': rewardStars,
      'reward_gems': rewardGems,
      'frequency': frequency,
      'description': description,
      'emoji': emoji,
    });
    if ((r.statusCode == 200 || r.statusCode == 201) && r.data is Map) {
      return Map<String, dynamic>.from(r.data as Map);
    }
    return {'detail': (r.data is Map) ? (r.data as Map)['detail'] : 'error'};
  }

  Future<void> deactivateCustomTask(String taskId) async {
    await _dio.post('v2/gamification/custom-tasks/$taskId/deactivate');
  }

  // ── Weekly family summary (Tier 3 / Phase N) ───────────────────────────
  Future<WeeklySummary> weeklySummary(String pairingId) async {
    final r = await _dio.get('v2/gamification/summary/week/$pairingId');
    if (r.statusCode == 200 && r.data is Map) {
      return WeeklySummary.fromJson(Map<String, dynamic>.from(r.data as Map));
    }
    return WeeklySummary.empty();
  }

  // ── Push token registration (Tier 3 / Phase O) ─────────────────────────
  Future<bool> registerPushToken({
    required String ownerId,
    required String ownerRole, // 'PARENT' | 'CHILD'
    required String token,
    String platform = 'ANDROID',
  }) async {
    final r = await _dio.post('v2/gamification/push/devices', data: {
      'owner_id': ownerId,
      'owner_role': ownerRole,
      'token': token,
      'platform': platform,
    });
    return r.statusCode == 200 || r.statusCode == 201;
  }
}

