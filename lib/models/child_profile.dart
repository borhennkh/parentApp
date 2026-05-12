class ChildProfile {
  final String id;
  final String name;
  final int age;
  final String avatarId;
  final DateTime createdAt;
  final String parentId;
  final String status; // 'pending_link' | 'active' | 'disabled' — read-only from backend

  const ChildProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.avatarId,
    required this.createdAt,
    required this.parentId,
    required this.status,
  });

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        id:        json['id']        as String,
        name:      json['name']      as String,
        age:       json['age']       as int,
        avatarId:  json['avatarId']  as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        parentId:  json['parentId']  as String,
        status:    json['status']    as String? ?? 'pending_link',
      );

  Map<String, dynamic> toJson() => {
        'id':        id,
        'name':      name,
        'age':       age,
        'avatarId':  avatarId,
        'createdAt': createdAt.toIso8601String(),
        'parentId':  parentId,
        'status':    status,
      };

  /// Resolves the avatar image asset path locally from [avatarId].
  String get avatarAssetPath => 'assets/avatars/$avatarId.png';
}
