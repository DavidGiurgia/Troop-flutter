enum PostType { text, media, link, poll }

class Post {
  final String id;
  final String authorId;
  final PostType type;
  final String? caption;
  final String? rootId;
  final String? parentId;
  final String? communityId;
  final bool anonymousPost;
  final List<String> mentions;
  final DateTime createdAt;
  final DateTime updatedAt;

  Post({
    required this.id,
    required this.authorId,
    required this.type,
    this.caption,
    this.rootId,
    this.parentId,
    this.communityId,
    this.anonymousPost = false,
    this.mentions = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    try {
      // Handle field name differences
      final authorId = json['author'] ?? json['userId'];
      final caption = json['caption'] ?? json['content'];

      return Post(
        id: _parseId(json['_id']),
        authorId: _parseId(authorId),
        type: _parsePostType(json['type']),
        caption: caption,
        rootId: _parseOptionalId(json['rootId']),
        parentId: _parseOptionalId(json['parentId']),
        communityId: _parseOptionalId(json['communityId']),
        anonymousPost: json['anonymousPost'] ?? false,
        mentions: _parseIdList(json['mentions']),
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
    } catch (e) {
      print('Error parsing Post from JSON: $e');
      print('Problematic JSON: $json');
      rethrow;
    }
  }

  static String _parseId(dynamic id) {
    if (id == null) throw FormatException('Required ID is null');
    return id.toString();
  }

  static String? _parseOptionalId(dynamic id) {
    if (id == null) return null;
    return id.toString();
  }

  static List<String> _parseIdList(dynamic ids) {
    if (ids == null) return [];
    if (ids is! List) return [];
    return ids.map((id) => id.toString()).toList();
  }

  static PostType _parsePostType(String type) {
    try {
      return PostType.values.firstWhere(
        (e) => e.toString().split('.').last == type,
        orElse: () => PostType.text, // default
      );
    } catch (e) {
      return PostType.text; // fallback to text if parsing fails
    }
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'author': authorId,
      'type': type.name,
      'caption': caption,
      'rootId': rootId,
      'parentId': parentId,
      'communityId': communityId,
      'anonymousPost': anonymousPost,
      'mentions': mentions,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  // empty
  factory Post.empty({bool anonymousPost = false, String? authorId}) {
    return Post(
      id: '',
      authorId: authorId ?? '',
      type: PostType.text,
      caption: null,
      rootId: null,
      parentId: null,
      communityId: null,
      anonymousPost: anonymousPost,
      mentions: [],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}
