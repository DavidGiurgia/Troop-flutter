import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/api/post_service.dart';
import 'package:zic_flutter/core/models/complete_post.dart';

// Change from FamilyAsyncNotifier to AsyncNotifier
class FriendsPostsNotifier extends AsyncNotifier<List<CompletePost>> {
  @override
  Future<List<CompletePost>> build() async {
    final posts = await PostService.getFriendsFeed();
    //filter isFromCommunity posts
    posts.removeWhere((post) => post.basePost.communityId != null);
    // Sort posts by createdAt in descending order
    posts.sort((a, b) => b.basePost.createdAt.compareTo(a.basePost.createdAt));
    return posts;
  }

  Future<void> refreshPosts() async {
    state = const AsyncLoading(); // Set to loading state
    state = await AsyncValue.guard(
      () => PostService.getFriendsFeed(),
    ); // Fetch and update
  }
}

final friendsPostsNotifier = AsyncNotifierProvider<FriendsPostsNotifier, List<CompletePost>>(
  FriendsPostsNotifier.new,
);

class CreatorPostsNotifier extends FamilyAsyncNotifier<List<CompletePost>, String> {
  @override
  Future<List<CompletePost>> build(String userId) async {
    try {
      final posts = await PostService.getCreatorPosts(userId);
      return posts;
    } catch (e, stackTrace) {
      return Future.error(e, stackTrace);
    }
  }
}

final creatorPostsProvider =
    AsyncNotifierProviderFamily<CreatorPostsNotifier, List<CompletePost>, String>(
      CreatorPostsNotifier.new,
    );

class PostRepliesNotifier extends FamilyAsyncNotifier<List<CompletePost>, String> {
  @override
  Future<List<CompletePost>> build(String postId) async {
    try {
      final replies = await PostService.getPostReplies(postId);
      return replies;
    } catch (e, stackTrace) {
      return Future.error(e, stackTrace);
    }
  }
}

final postRepliesProvider =
    AsyncNotifierProviderFamily<PostRepliesNotifier, List<CompletePost>, String>(
      PostRepliesNotifier.new,
    );

final postByIdProvider = FutureProvider.family<CompletePost?, String>((
  ref,
  postId,
) async {
  if (postId.isEmpty) {
    return null;
  }
  return await PostService.getPostById(postId);
});


//final userPosts = ref.watch(userPostsProvider(userId));

//final creatorPosts = ref.watch(creatorPostsProvider(creatorId));

//final replies = ref.watch(postRepliesProvider(postId));

//final postAsync = ref.watch(postByIdProvider(postId));