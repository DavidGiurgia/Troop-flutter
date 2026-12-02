import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/user.dart';

enum JoinPolicy {
  open,
  approval;

  static JoinPolicy parse(dynamic v) => v == 'approval' ? approval : open;
}

enum CommunityRole {
  creator,
  admin,
  member,
  pending,
  invited,
  none;

  static CommunityRole parse(dynamic v) =>
      CommunityRole.values.firstWhere((r) => r.name == v, orElse: () => none);

  bool get isMember => this == creator || this == admin || this == member;
  bool get isAdmin => this == creator || this == admin;
}

class Community {
  final String id;
  final String name;
  final String description;
  final String? bannerUrl;
  final String creatorId;
  final JoinPolicy joinPolicy;
  final bool onlyAdminsCanPost;
  final bool allowAnonymousPosts;
  final List<String> rules;
  final int memberCount;
  final CommunityRole myRole;
  final bool canPost;
  final int pendingRequestCount;
  final DateTime createdAt;

  const Community({
    required this.id,
    required this.name,
    required this.description,
    this.bannerUrl,
    required this.creatorId,
    required this.joinPolicy,
    required this.onlyAdminsCanPost,
    required this.allowAnonymousPosts,
    required this.rules,
    required this.memberCount,
    required this.myRole,
    required this.canPost,
    required this.pendingRequestCount,
    required this.createdAt,
  });

  /// Whether the current user can read the posts.
  bool get canRead => joinPolicy == JoinPolicy.open || myRole.isMember;

  factory Community.fromJson(Json json) => Community(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    bannerUrl: json['bannerUrl'] as String?,
    creatorId: json['creatorId'] as String? ?? '',
    joinPolicy: JoinPolicy.parse(json['joinPolicy']),
    onlyAdminsCanPost: json['onlyAdminsCanPost'] as bool? ?? false,
    allowAnonymousPosts: json['allowAnonymousPosts'] as bool? ?? true,
    rules: parseStrings(json['rules']),
    memberCount: parseInt(json['memberCount']),
    myRole: CommunityRole.parse(json['myRole']),
    canPost: json['canPost'] as bool? ?? false,
    pendingRequestCount: parseInt(json['pendingRequestCount']),
    createdAt: parseDate(json['createdAt']),
  );
}

class CommunityMember extends UserSummary {
  final CommunityRole role;

  const CommunityMember({
    required super.id,
    required super.username,
    required super.fullname,
    super.avatarUrl,
    required this.role,
  });

  factory CommunityMember.fromJson(Json json) => CommunityMember(
    id: json['id'] as String,
    username: json['username'] as String? ?? '',
    fullname: json['fullname'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    role: CommunityRole.parse(json['role']),
  );
}
