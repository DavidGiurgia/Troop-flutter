import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/user.dart';

enum NotificationType {
  friendRequest('friend_request'),
  friendAccepted('friend_accepted'),
  postReply('post_reply'),
  postLike('post_like'),
  postMention('post_mention'),
  communityJoinRequest('community_join_request'),
  communityRequestAccepted('community_request_accepted'),
  communityInvite('community_invite'),
  roomInvite('room_invite'),
  unknown('unknown');

  final String value;
  const NotificationType(this.value);

  static NotificationType parse(dynamic v) => NotificationType.values
      .firstWhere((t) => t.value == v, orElse: () => unknown);
}

class NotificationPostRef {
  final String id;
  final String caption;

  const NotificationPostRef(this.id, this.caption);

  factory NotificationPostRef.fromJson(Json json) => NotificationPostRef(
    json['id'] as String,
    json['caption'] as String? ?? '',
  );
}

class NotificationCommunityRef {
  final String id;
  final String name;
  final String? bannerUrl;

  const NotificationCommunityRef(this.id, this.name, this.bannerUrl);

  factory NotificationCommunityRef.fromJson(Json json) =>
      NotificationCommunityRef(
        json['id'] as String,
        json['name'] as String? ?? '',
        json['bannerUrl'] as String?,
      );
}

class NotificationRoomRef {
  final String id;
  final String topic;

  const NotificationRoomRef(this.id, this.topic);

  factory NotificationRoomRef.fromJson(Json json) =>
      NotificationRoomRef(json['id'] as String, json['topic'] as String? ?? '');
}

class AppNotification {
  final String id;
  final NotificationType type;

  /// Null when hidden (anonymous posts).
  final UserSummary? actor;
  final NotificationPostRef? post;
  final NotificationCommunityRef? community;
  final NotificationRoomRef? room;
  final bool read;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    this.actor,
    this.post,
    this.community,
    this.room,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Json json) => AppNotification(
    id: json['id'] as String,
    type: NotificationType.parse(json['type']),
    actor: parseOrNull(json['actor'], UserSummary.fromJson),
    post: parseOrNull(json['post'], NotificationPostRef.fromJson),
    community: parseOrNull(json['community'], NotificationCommunityRef.fromJson),
    room: parseOrNull(json['room'], NotificationRoomRef.fromJson),
    read: json['read'] as bool? ?? false,
    createdAt: parseDate(json['createdAt']),
  );

  AppNotification markRead() => AppNotification(
    id: id,
    type: type,
    actor: actor,
    post: post,
    community: community,
    room: room,
    read: true,
    createdAt: createdAt,
  );

  /// Human sentence, without the actor name (rendered bold separately).
  String get text => switch (type) {
    NotificationType.friendRequest => 'sent you a friend request',
    NotificationType.friendAccepted => 'accepted your friend request',
    NotificationType.postReply => 'replied to your post',
    NotificationType.postLike => 'liked your post',
    NotificationType.postMention => 'mentioned you in a post',
    NotificationType.communityJoinRequest =>
      'wants to join ${community?.name ?? 'your community'}',
    NotificationType.communityRequestAccepted =>
      'accepted you into ${community?.name ?? 'a community'}',
    NotificationType.communityInvite =>
      'invited you to join ${community?.name ?? 'a community'}',
    NotificationType.roomInvite =>
      'added you to ${room?.topic.isNotEmpty == true ? room!.topic : 'a chat'}',
    NotificationType.unknown => 'sent you a notification',
  };
}
