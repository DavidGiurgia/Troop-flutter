import 'package:zic_flutter/core/models/link.dart';
import 'package:zic_flutter/core/models/media_post.dart';
import 'package:zic_flutter/core/models/poll.dart';
import 'package:zic_flutter/core/models/post.dart';

class CompletePost {
  final Post basePost;
  final MediaPost? mediaPost;
  final LinkPost? linkPost;
  final PollPost? pollPost;

  CompletePost({
    required this.basePost,
    this.mediaPost,
    this.linkPost,
    this.pollPost,
  });

  factory CompletePost.fromJson(Map<String, dynamic> json) {
    try {
      final basePost = Post.fromJson(json);

      // Handle type-specific data
      switch (basePost.type) {
        case PostType.media:
          return CompletePost(
            basePost: basePost,
            mediaPost: MediaPost.fromJson(json['mediaData'] ?? {}),
            linkPost: null,
            pollPost: null,
          );

        case PostType.link:
          return CompletePost(
            basePost: basePost,
            linkPost: LinkPost.fromJson(json['linkData'] ?? {}),
            mediaPost: null,
            pollPost: null,
          );

        case PostType.poll:
          return CompletePost(
            basePost: basePost,
            pollPost: PollPost.fromJson(json['pollData'] ?? {}),
            mediaPost: null,
            linkPost: null,
          );

        default:
          return CompletePost(
            basePost: basePost,
            mediaPost: null,
            linkPost: null,
            pollPost: null,
          );
      }
    } catch (e, stackTrace) {
      print('Error parsing CompletePost: $e');
      print('Stack trace: $stackTrace');
      print('Problematic JSON: $json');
      rethrow;
    }
  }

  Map<String, dynamic> toJson() {
    final data = basePost.toJson();

    if (mediaPost != null) {
      data['mediaData'] = mediaPost!.toJson();
    }
    if (linkPost != null) {
      data['linkData'] = linkPost!.toJson();
    }
    if (pollPost != null) {
      data['pollData'] = pollPost!.toJson();
    }

    return data;
  }

  //empty constructor for creating an empty post
  CompletePost.empty()
    : basePost = Post.empty(),
      mediaPost = null,
      linkPost = null,
      pollPost = null;
}
