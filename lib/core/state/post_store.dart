import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/repositories/posts_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/paged.dart';

/// Every post the app has loaded, by id.
///
/// Lists (feeds, profiles, replies) only keep ids and read posts from here,
/// so a like, vote, edit or delete shows up everywhere at once.
class PostStore extends Notifier<Map<String, Post>> {
  @override
  Map<String, Post> build() {
    ref.watch(sessionUserIdProvider); // reset on logout / account switch
    return const {};
  }

  PostsRepository get _repo => ref.read(postsRepositoryProvider);

  void upsertAll(Iterable<Post> posts) {
    if (posts.isEmpty) return;
    state = {...state, for (final p in posts) p.id: p};
  }

  void upsert(Post post) => upsertAll([post]);

  void _update(String id, Post Function(Post post) change) {
    final post = state[id];
    if (post != null) state = {...state, id: change(post)};
  }

  void _remove(Iterable<String> ids) {
    final next = Map.of(state);
    for (final id in ids) {
      next.remove(id);
    }
    state = next;
  }

  /// Optimistic like/unlike, rolled back on failure.
  Future<void> toggleLike(String id) async {
    final post = state[id];
    if (post == null) return;
    final like = !post.likedByMe;
    _update(
      id,
      (p) => p.copyWith(
        likedByMe: like,
        likeCount: (p.likeCount + (like ? 1 : -1)).clamp(0, 1 << 30),
      ),
    );
    try {
      final (count, liked) = await _repo.setLiked(id, like);
      _update(id, (p) => p.copyWith(likeCount: count, likedByMe: liked));
    } catch (e) {
      _update(
        id,
        (p) => p.copyWith(likedByMe: post.likedByMe, likeCount: post.likeCount),
      );
      rethrow;
    }
  }

  /// Votes, changes the vote, or (same option again) removes it.
  Future<void> vote(String id, int option) async {
    final post = state[id];
    final poll = post?.poll;
    if (post == null || poll == null) return;
    final remove = poll.myVote == option;
    _update(id, (p) => p.copyWith(poll: _optimisticPoll(poll, remove ? null : option)));
    try {
      final updated = remove ? await _repo.unvote(id) : await _repo.vote(id, option);
      _update(id, (p) => p.copyWith(poll: updated));
    } catch (e) {
      _update(id, (p) => p.copyWith(poll: poll));
      rethrow;
    }
  }

  Poll _optimisticPoll(Poll poll, int? option) {
    final votes = [for (final o in poll.options) o.votes];
    var total = poll.totalVotes;
    if (poll.myVote != null) {
      votes[poll.myVote!]--;
      total--;
    }
    if (option != null) {
      votes[option]++;
      total++;
    }
    return Poll(
      options: [
        for (var i = 0; i < votes.length; i++)
          PollOption(poll.options[i].text, votes[i]),
      ],
      totalVotes: total,
      myVote: option,
    );
  }

  Future<void> reveal(String id) async => upsert(await _repo.reveal(id));

  Future<void> editCaption(String id, String caption) async =>
      upsert(await _repo.update(id, caption: caption));

  Future<void> delete(String id) async {
    final post = state[id];
    await _repo.delete(id);
    _remove([id]);
    if (post?.parentId != null) {
      _update(post!.parentId!, (p) => p.copyWith(replyCount: (p.replyCount - 1).clamp(0, 1 << 30)));
    }
  }

  /// Adds a freshly created post (and bumps the parent's reply count).
  void added(Post post) {
    upsert(post);
    if (post.parentId != null) {
      _update(post.parentId!, (p) => p.copyWith(replyCount: p.replyCount + 1));
    }
  }

  /// Re-fetches one post; drops it if it no longer exists.
  Future<Post?> fetch(String id) async {
    try {
      final post = await _repo.get(id);
      upsert(post);
      return post;
    } on ApiException catch (e) {
      if (e.isNotFound) _remove([id]);
      rethrow;
    }
  }
}

final postStoreProvider = NotifierProvider<PostStore, Map<String, Post>>(
  PostStore.new,
);

/// One post from the store (null once deleted or not loaded).
final postProvider = Provider.autoDispose.family<Post?, String>(
  (ref, id) => ref.watch(postStoreProvider.select((posts) => posts[id])),
);

/// A paginated list of post ids whose posts live in [postStoreProvider].
abstract class PostListNotifier<A> extends PagedNotifier<String, A> {
  Future<PageResult<Post>> fetchPosts(A arg, String? cursor);

  @override
  Future<PageResult<String>> fetchPage(A arg, String? cursor) async {
    final page = await fetchPosts(arg, cursor);
    ref.read(postStoreProvider.notifier).upsertAll(page.items);
    return PageResult(page.items.map((p) => p.id).toList(), page.nextCursor);
  }
}

class FeedNotifier extends PostListNotifier<FeedScope> {
  @override
  Future<PageResult<Post>> fetchPosts(FeedScope arg, String? cursor) =>
      ref.read(postsRepositoryProvider).feed(arg, cursor: cursor);
}

final feedProvider = AsyncNotifierProvider.autoDispose
    .family<FeedNotifier, Paged<String>, FeedScope>(FeedNotifier.new);

typedef UserPostsArg = ({String userId, ProfileFilter filter});

class UserPostsNotifier extends PostListNotifier<UserPostsArg> {
  @override
  Future<PageResult<Post>> fetchPosts(UserPostsArg arg, String? cursor) => ref
      .read(postsRepositoryProvider)
      .userPosts(arg.userId, arg.filter, cursor: cursor);
}

final userPostsProvider = AsyncNotifierProvider.autoDispose
    .family<UserPostsNotifier, Paged<String>, UserPostsArg>(
      UserPostsNotifier.new,
    );

class CommunityPostsNotifier extends PostListNotifier<String> {
  @override
  Future<PageResult<Post>> fetchPosts(String arg, String? cursor) => ref
      .read(postsRepositoryProvider)
      .communityPosts(arg, cursor: cursor);
}

final communityPostsProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityPostsNotifier, Paged<String>, String>(
      CommunityPostsNotifier.new,
    );

/// Replies, oldest first.
class RepliesNotifier extends PostListNotifier<String> {
  @override
  Future<PageResult<Post>> fetchPosts(String arg, String? cursor) =>
      ref.read(postsRepositoryProvider).replies(arg, cursor: cursor);
}

final repliesProvider = AsyncNotifierProvider.autoDispose
    .family<RepliesNotifier, Paged<String>, String>(RepliesNotifier.new);

/// Parents above a reply (top-level first), cached in the store.
final threadProvider = FutureProvider.autoDispose.family<List<String>, String>((
  ref,
  postId,
) async {
  final posts = await ref.read(postsRepositoryProvider).thread(postId);
  ref.read(postStoreProvider.notifier).upsertAll(posts);
  return posts.map((p) => p.id).toList();
});

/// Loads a single post into the store (for deep links / notifications).
final postLoaderProvider = FutureProvider.autoDispose.family<void, String>((
  ref,
  id,
) async {
  if (ref.read(postStoreProvider).containsKey(id)) return;
  await ref.read(postStoreProvider.notifier).fetch(id);
});
