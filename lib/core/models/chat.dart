import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/user.dart';

enum RoomType {
  private,
  group,
  temporary;

  static RoomType parse(dynamic v) =>
      RoomType.values.firstWhere((t) => t.name == v, orElse: () => group);
}

class LastMessage {
  final String id;
  final String? senderId;
  final String senderName;
  final String content;
  final DateTime createdAt;

  const LastMessage({
    required this.id,
    this.senderId,
    required this.senderName,
    required this.content,
    required this.createdAt,
  });

  factory LastMessage.fromJson(Json json) => LastMessage(
    id: json['id'] as String,
    senderId: json['senderId'] as String?,
    senderName: json['senderName'] as String? ?? '',
    content: json['content'] as String? ?? '',
    createdAt: parseDate(json['createdAt']),
  );
}

class Room {
  final String id;
  final RoomType type;
  final String topic;
  final String creatorId;
  final List<UserSummary> participants;
  final String? joinCode;
  final bool allowJoinCode;
  final DateTime? expiresAt;
  final LastMessage? lastMessage;
  final DateTime lastActivityAt;
  final int unreadCount;
  final DateTime createdAt;

  const Room({
    required this.id,
    required this.type,
    required this.topic,
    required this.creatorId,
    required this.participants,
    this.joinCode,
    required this.allowJoinCode,
    this.expiresAt,
    this.lastMessage,
    required this.lastActivityAt,
    required this.unreadCount,
    required this.createdAt,
  });

  bool get isPrivate => type == RoomType.private;
  bool get isTemporary => type == RoomType.temporary;
  bool get isExpired => expiresAt != null && expiresAt!.isBefore(DateTime.now());

  /// The other person in a private chat.
  UserSummary? otherParticipant(String meId) {
    for (final p in participants) {
      if (p.id != meId) return p;
    }
    return null;
  }

  /// What to show as the chat's name.
  String title(String meId) {
    if (isPrivate) return otherParticipant(meId)?.displayName ?? 'Chat';
    if (topic.isNotEmpty) return topic;
    final others = participants.where((p) => p.id != meId).toList();
    if (others.isEmpty) return 'Just you';
    return others.map((p) => p.displayName.split(' ').first).join(', ');
  }

  factory Room.fromJson(Json json) => Room(
    id: json['id'] as String,
    type: RoomType.parse(json['type']),
    topic: json['topic'] as String? ?? '',
    creatorId: json['creatorId'] as String? ?? '',
    participants: parseList(json['participants'], UserSummary.fromJson),
    joinCode: json['joinCode'] as String?,
    allowJoinCode: json['allowJoinCode'] as bool? ?? false,
    expiresAt: parseDateOrNull(json['expiresAt']),
    lastMessage: parseOrNull(json['lastMessage'], LastMessage.fromJson),
    lastActivityAt: parseDate(json['lastActivityAt']),
    unreadCount: parseInt(json['unreadCount']),
    createdAt: parseDate(json['createdAt']),
  );

  Room copyWith({int? unreadCount}) => Room(
    id: id,
    type: type,
    topic: topic,
    creatorId: creatorId,
    participants: participants,
    joinCode: joinCode,
    allowJoinCode: allowJoinCode,
    expiresAt: expiresAt,
    lastMessage: lastMessage,
    lastActivityAt: lastActivityAt,
    unreadCount: unreadCount ?? this.unreadCount,
    createdAt: createdAt,
  );
}

class RoomPreview {
  final String id;
  final String topic;
  final int participantCount;
  final DateTime? expiresAt;

  const RoomPreview({
    required this.id,
    required this.topic,
    required this.participantCount,
    this.expiresAt,
  });

  factory RoomPreview.fromJson(Json json) => RoomPreview(
    id: json['id'] as String,
    topic: json['topic'] as String? ?? '',
    participantCount: parseInt(json['participantCount']),
    expiresAt: parseDateOrNull(json['expiresAt']),
  );
}

class ReplyPreview {
  final String id;
  final String content;
  final String senderName;
  final bool deleted;

  const ReplyPreview({
    required this.id,
    required this.content,
    required this.senderName,
    required this.deleted,
  });

  factory ReplyPreview.fromJson(Json json) => ReplyPreview(
    id: json['id'] as String,
    content: json['content'] as String? ?? '',
    senderName: json['senderName'] as String? ?? '',
    deleted: json['deleted'] as bool? ?? false,
  );
}

enum SendStatus { sent, sending, failed }

class Message {
  final String id;
  final String roomId;
  final UserSummary? sender;
  final String content;
  final ReplyPreview? replyTo;
  final bool edited;
  final bool deleted;
  final DateTime createdAt;

  /// Local-only state for optimistic sends.
  final SendStatus status;

  const Message({
    required this.id,
    required this.roomId,
    this.sender,
    required this.content,
    this.replyTo,
    this.edited = false,
    this.deleted = false,
    required this.createdAt,
    this.status = SendStatus.sent,
  });

  bool get isPending => status != SendStatus.sent;

  factory Message.fromJson(Json json) => Message(
    id: json['id'] as String,
    roomId: json['roomId'] as String,
    sender: parseOrNull(json['sender'], UserSummary.fromJson),
    content: json['content'] as String? ?? '',
    replyTo: parseOrNull(json['replyTo'], ReplyPreview.fromJson),
    edited: json['edited'] as bool? ?? false,
    deleted: json['deleted'] as bool? ?? false,
    createdAt: parseDate(json['createdAt']),
  );

  Message copyWith({SendStatus? status}) => Message(
    id: id,
    roomId: roomId,
    sender: sender,
    content: content,
    replyTo: replyTo,
    edited: edited,
    deleted: deleted,
    createdAt: createdAt,
    status: status ?? this.status,
  );
}
