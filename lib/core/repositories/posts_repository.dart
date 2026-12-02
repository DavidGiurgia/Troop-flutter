import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/network/api_client.dart';

enum FeedScope { all, friends }

enum ProfileFilter { posts, replies, media }

class PostDraft {
  final PostType type;
  final String caption;
  final bool anonymous;
  final String? communityId;
  final String? parentId;
  final List<MediaItem> media;
  final List<String> pollOptions;
  final String? linkUrl;

  const PostDraft({
    required this.type,
    this.caption = '',
    this.anonymous = false,
    this.communityId,
    this.parentId,
    this.media = const [],
    this.pollOptions = const [],
    this.linkUrl,
  });

  Json toJson() => {
    'type': type.name,
    if (caption.isNotEmpty) 'caption': caption,
    'anonymous': anonymous,
    if (communityId != null) 'communityId': communityId,
    if (parentId != null) 'parentId': parentId,
    if (type == PostType.media) 'media': media.map((m) => m.toJson()).toList(),
    if (type == PostType.poll) 'poll': {'options': pollOptions},
    if (type == PostType.link) 'link': {'url': linkUrl},
  };
}

class PostsRepository {
  final ApiClient _api;

  PostsRepository(this._api);

  Future<PageResult<Post>> _page(String path, Map<String, dynamic> q) async =>
      PageResult.fromJson(await _api.get<Json>(path, query: q), Post.fromJson);

  Future<PageResult<Post>> feed(FeedScope scope, {String? cursor}) =>
      _page('/posts/feed', {'scope': scope.name, 'cursor': cursor});

  Future<PageResult<Post>> userPosts(
    String userId,
    ProfileFilter filter, {
    String? cursor,
  }) => _page('/users/$userId/posts', {'filter': filter.name, 'cursor': cursor});

  Future<PageResult<Post>> communityPosts(String communityId, {String? cursor}) =>
      _page('/communities/$communityId/posts', {'cursor': cursor});

  Future<PageResult<Post>> replies(String postId, {String? cursor}) =>
      _page('/posts/$postId/replies', {'cursor': cursor});

  Future<List<Post>> thread(String postId) async =>
      parseList(await _api.get('/posts/$postId/thread'), Post.fromJson);

  Future<Post> get(String id) async =>
      Post.fromJson(await _api.get<Json>('/posts/$id'));

  Future<Post> create(PostDraft draft) async =>
      Post.fromJson(await _api.post<Json>('/posts', data: draft.toJson()));

  Future<Post> update(
    String id, {
    String? caption,
    List<MediaItem>? media,
    List<String>? pollOptions,
    String? linkUrl,
  }) async => Post.fromJson(
    await _api.patch<Json>(
      '/posts/$id',
      data: {
        if (caption != null) 'caption': caption,
        if (media != null) 'media': media.map((m) => m.toJson()).toList(),
        if (pollOptions != null) 'poll': {'options': pollOptions},
        if (linkUrl != null) 'link': {'url': linkUrl},
      },
    ),
  );

  Future<void> delete(String id) => _api.delete('/posts/$id');

  Future<Post> reveal(String id) async =>
      Post.fromJson(await _api.patch<Json>('/posts/$id/reveal'));

  /// Returns (likeCount, likedByMe).
  Future<(int, bool)> setLiked(String id, bool liked) async {
    final res = liked
        ? await _api.post<Json>('/posts/$id/like')
        : await _api.delete<Json>('/posts/$id/like');
    return (parseInt(res['likeCount']), res['likedByMe'] == true);
  }

  Future<Poll> vote(String id, int option) async => Poll.fromJson(
    await _api.post<Json>('/posts/$id/vote', data: {'option': option}),
  );

  Future<Poll> unvote(String id) async =>
      Poll.fromJson(await _api.delete<Json>('/posts/$id/vote'));
}

final postsRepositoryProvider = Provider(
  (ref) => PostsRepository(ref.watch(apiClientProvider)),
);
