import 'package:zic_flutter/core/models/json.dart';

/// The minimal user info embedded everywhere (posts, messages, ...).
class UserSummary {
  final String id;
  final String username;
  final String fullname;
  final String? avatarUrl;

  const UserSummary({
    required this.id,
    required this.username,
    required this.fullname,
    this.avatarUrl,
  });

  String get displayName => fullname.isNotEmpty ? fullname : username;

  factory UserSummary.fromJson(Json json) => UserSummary(
    id: json['id'] as String,
    username: json['username'] as String? ?? '',
    fullname: json['fullname'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
  );

  @override
  bool operator ==(Object other) => other is UserSummary && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum Relationship {
  self,
  friends,
  outgoingRequest,
  incomingRequest,
  blocked,
  none;

  static Relationship parse(dynamic v) => switch (v) {
    'self' => self,
    'friends' => friends,
    'outgoing_request' => outgoingRequest,
    'incoming_request' => incomingRequest,
    'blocked' => blocked,
    _ => none,
  };
}

/// Another user's profile as seen by the current user.
class UserProfile extends UserSummary {
  final String bio;
  final int friendCount;
  final int mutualFriendCount;
  final Relationship relationship;
  final DateTime createdAt;

  const UserProfile({
    required super.id,
    required super.username,
    required super.fullname,
    super.avatarUrl,
    required this.bio,
    required this.friendCount,
    required this.mutualFriendCount,
    required this.relationship,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Json json) => UserProfile(
    id: json['id'] as String,
    username: json['username'] as String? ?? '',
    fullname: json['fullname'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    bio: json['bio'] as String? ?? '',
    friendCount: parseInt(json['friendCount']),
    mutualFriendCount: parseInt(json['mutualFriendCount']),
    relationship: Relationship.parse(json['relationship']),
    createdAt: parseDate(json['createdAt']),
  );

  UserProfile copyWith({Relationship? relationship, int? friendCount}) =>
      UserProfile(
        id: id,
        username: username,
        fullname: fullname,
        avatarUrl: avatarUrl,
        bio: bio,
        friendCount: friendCount ?? this.friendCount,
        mutualFriendCount: mutualFriendCount,
        relationship: relationship ?? this.relationship,
        createdAt: createdAt,
      );
}

/// The signed-in user's own account.
class Me extends UserSummary {
  final String email;
  final String bio;
  final int friendCount;
  final Set<String> friendIds;
  final Set<String> incomingRequestIds;
  final Set<String> outgoingRequestIds;
  final Set<String> blockedIds;
  final DateTime createdAt;

  const Me({
    required super.id,
    required super.username,
    required super.fullname,
    super.avatarUrl,
    required this.email,
    required this.bio,
    required this.friendCount,
    required this.friendIds,
    required this.incomingRequestIds,
    required this.outgoingRequestIds,
    required this.blockedIds,
    required this.createdAt,
  });

  factory Me.fromJson(Json json) => Me(
    id: json['id'] as String,
    username: json['username'] as String? ?? '',
    fullname: json['fullname'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    email: json['email'] as String? ?? '',
    bio: json['bio'] as String? ?? '',
    friendCount: parseInt(json['friendCount']),
    friendIds: parseStrings(json['friendIds']).toSet(),
    incomingRequestIds: parseStrings(json['incomingRequestIds']).toSet(),
    outgoingRequestIds: parseStrings(json['outgoingRequestIds']).toSet(),
    blockedIds: parseStrings(json['blockedIds']).toSet(),
    createdAt: parseDate(json['createdAt']),
  );

  bool isFriend(String userId) => friendIds.contains(userId);
}
