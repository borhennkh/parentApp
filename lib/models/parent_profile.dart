import 'child_profile.dart';

class ParentProfile {
  final String id;
  final String keycloakId;           // injected from JWT by AuthService — not in backend DTO
  final String username;
  final bool hasCompletedOnboarding; // defaults to false until backend implements it
  final DateTime createdAt;          // returned by backend since Phase 1 hardening
  final List<ChildProfile> children;

  const ParentProfile({
    required this.id,
    required this.keycloakId,
    required this.username,
    required this.hasCompletedOnboarding,
    required this.createdAt,
    required this.children,
  });

  factory ParentProfile.fromJson(Map<String, dynamic> json) => ParentProfile(
        id:                     json['id'] as String,
        keycloakId:             json['keycloakId'] as String? ?? '',
        username:               json['username'] as String,
        hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
        createdAt:              DateTime.parse(json['createdAt'] as String),
        children: (json['children'] as List<dynamic>)
            .map((c) => ChildProfile.fromJson(c as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'keycloakId': keycloakId,
        'username': username,
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'createdAt': createdAt.toIso8601String(),
        'children': children.map((c) => c.toJson()).toList(),
      };
}
