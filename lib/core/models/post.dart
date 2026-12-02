import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/user.dart';

enum PostType {
  text,
  media,
  link,
  poll;

  static PostType parse(dynamic v) =>
      PostType.values.firstWhere((t) => t.name == v, orElse: () => text);
}

enum MediaKind {
  image,
  video;

  static MediaKind parse(dynamic v) => v == 'video' ? video : image;
}

class MediaItem {
  final String url;
  final String publicId;
  final MediaKind type;
  final int? width;
  final int? height;
  final double? duration;
  final String? thumbnailUrl;

  const MediaItem({
    required this.url,
    required this.publicId,
    required this.type,
    this.width,
    this.height,
    this.duration,
    this.thumbnailUrl,
  });

  bool get isVideo => type == MediaKind.video;

  /// Width / height when known.
  double? get aspectRatio =>
      (width ?? 0) > 0 && (height ?? 0) > 0 ? width! / height! : null;

  factory MediaItem.fromJson(Json json) => MediaItem(
    url: json['url'] as String,
    publicId: json['publicId'] as String? ?? '',
    type: MediaKind.parse(json['type']),
    width: (json['width'] as num?)?.toInt(),
    height: (json['height'] as num?)?.toInt(),
    duration: parseDoubleOrNull(json['duration']),
    thumbnailUrl: json['thumbnailUrl'] as String?,
  );

  Json toJson() => {
    'url': url,
    'publicId': publicId,
    'type': type.name,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
    if (duration != null) 'duration': duration,
  };
}

class PollOption {
  final String text;
  final int votes;

  const PollOption(this.text, this.votes);

  factory PollOption.fromJson(Json json) =>
      PollOption(json['text'] as String? ?? '', parseInt(json['votes']));
}

class Poll {
  final List<PollOption> options;
  final int totalVotes;
  final int? myVote;

  const Poll({required this.options, required this.totalVotes, this.myVote});

  bool get hasVoted => myVote != null;

  double share(int index) =>
      totalVotes == 0 ? 0 : options[index].votes / totalVotes;

  factory Poll.fromJson(Json json) => Poll(
    options: parseList(json['options'], PollOption.fromJson),
    totalVotes: parseInt(json['totalVotes']),
    myVote: (json['myVote'] as num?)?.toInt(),
  );
}

class LinkInfo {
  final String url;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? siteName;

  const LinkInfo({
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
    this.siteName,
  });

  factory LinkInfo.fromJson(Json json) => LinkInfo(
    url: json['url'] as String? ?? '',
    title: json['title'] as String?,
    description: json['description'] as String?,
    imageUrl: json['imageUrl'] as String?,
    siteName: json['siteName'] as String?,
  );
}

class CommunityRef {
  final String id;
  final String name;
  final String? bannerUrl;

  const CommunityRef({required this.id, required this.name, this.bannerUrl});

  factory CommunityRef.fromJson(Json json) => CommunityRef(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    bannerUrl: json['bannerUrl'] as String?,
  );
}

class ReplyingTo {
  final String postId;

  /// Null when the parent post is anonymous.
  final String? username;

  const ReplyingTo(this.postId, this.username);

  factory ReplyingTo.fromJson(Json json) =>
      ReplyingTo(json['postId'] as String, json['username'] as String?);
}

class Post {
  final String id;
  final PostType type;
  final String caption;
  final bool anonymous;
  final bool isMine;

  /// Null for other people's anonymous posts.
  final UserSummary? author;
  final CommunityRef? community;
  final String? parentId;
  final String? rootId;
  final ReplyingTo? replyingTo;
  final List<MediaItem> media;
  final Poll? poll;
  final LinkInfo? link;
  final int replyCount;
  final int likeCount;
  final bool likedByMe;
  final DateTime? editedAt;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.type,
    required this.caption,
    required this.anonymous,
    required this.isMine,
    this.author,
    this.community,
    this.parentId,
    this.rootId,
    this.replyingTo,
    this.media = const [],
    this.poll,
    this.link,
    this.replyCount = 0,
    this.likeCount = 0,
    this.likedByMe = false,
    this.editedAt,
    required this.createdAt,
  });

  bool get isReply => parentId != null;

  factory Post.fromJson(Json json) => Post(
    id: json['id'] as String,
    type: PostType.parse(json['type']),
    caption: json['caption'] as String? ?? '',
    anonymous: json['anonymous'] as bool? ?? false,
    isMine: json['isMine'] as bool? ?? false,
    author: parseOrNull(json['author'], UserSummary.fromJson),
    community: parseOrNull(json['community'], CommunityRef.fromJson),
    parentId: json['parentId'] as String?,
    rootId: json['rootId'] as String?,
    replyingTo: parseOrNull(json['replyingTo'], ReplyingTo.fromJson),
    media: parseList(json['media'], MediaItem.fromJson),
    poll: parseOrNull(json['poll'], Poll.fromJson),
    link: parseOrNull(json['link'], LinkInfo.fromJson),
    replyCount: parseInt(json['replyCount']),
    likeCount: parseInt(json['likeCount']),
    likedByMe: json['likedByMe'] as bool? ?? false,
    editedAt: parseDateOrNull(json['editedAt']),
    createdAt: parseDate(json['createdAt']),
  );

  Post copyWith({
    String? caption,
    bool? anonymous,
    UserSummary? author,
    List<MediaItem>? media,
    Poll? poll,
    LinkInfo? link,
    int? replyCount,
    int? likeCount,
    bool? likedByMe,
    DateTime? editedAt,
  }) => Post(
    id: id,
    type: type,
    caption: caption ?? this.caption,
    anonymous: anonymous ?? this.anonymous,
    isMine: isMine,
    author: author ?? this.author,
    community: community,
    parentId: parentId,
    rootId: rootId,
    replyingTo: replyingTo,
    media: media ?? this.media,
    poll: poll ?? this.poll,
    link: link ?? this.link,
    replyCount: replyCount ?? this.replyCount,
    likeCount: likeCount ?? this.likeCount,
    likedByMe: likedByMe ?? this.likedByMe,
    editedAt: editedAt ?? this.editedAt,
    createdAt: createdAt,
  );
}
