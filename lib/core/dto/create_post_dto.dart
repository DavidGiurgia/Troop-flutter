// create_post_dto.dart
import 'package:zic_flutter/core/models/post.dart';

class CreatePostDto {
  final String authorId;
  final PostType type;
  final String? caption;
  final String? rootId;
  final String? parentId;
  final String? communityId;
  final bool anonymousPost;
  final List<String> mentions;
  final dynamic specificData; // Depends on post type

  CreatePostDto({
    required this.authorId,
    required this.type,
    this.caption,
    this.rootId,
    this.parentId,
    this.communityId,
    this.anonymousPost = false,
    this.mentions = const [],
    this.specificData,
  });

  Map<String, dynamic> toJson() {
    return {
      'authorId': authorId,
      'type': type.name,
      'caption': caption,
      'rootId': rootId,
      'parentId': parentId,
      'communityId': communityId,
      'anonymousPost': anonymousPost,
      'mentions': mentions,
      'specificData': _transformSpecificData(),
    };
  }

  dynamic _transformSpecificData() {
    switch (type) {
      case PostType.media:
        return {'files': specificData}; // List<MediaItem>
      case PostType.poll:
        return {'options': specificData}; // List<String> (option texts)
      case PostType.link:
        return {'url': specificData}; // String URL
      default:
        return null;
    }
  }
}

// update_post_dto.dart
class UpdatePostDto {
  final String? caption;
  final bool? anonymousPost;
  final dynamic specificData; // Depends on post type

  UpdatePostDto({
    this.caption,
    this.anonymousPost,
    this.specificData,
  });

  Map<String, dynamic> toJson() {
    return {
      'caption': caption,
      'anonymousPost': anonymousPost,
      'specificData': _transformSpecificData(),
    };
  }

  dynamic _transformSpecificData() {
    if (specificData == null) return null;
    
    // This assumes specificData is already in the correct format
    // that your backend expects for updates
    return specificData;
  }
}