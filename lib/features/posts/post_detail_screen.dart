import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/posts/composer_screen.dart';
import 'package:zic_flutter/features/posts/widgets/post_card.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/paged_list.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// A post with the thread above it and its replies below.
class PostDetailScreen extends ConsumerWidget {
  final String postId;

  const PostDetailScreen({super.key, required this.postId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loader = ref.watch(postLoaderProvider(postId));
    final post = ref.watch(postProvider(postId));

    Widget body;
    if (post != null) {
      body = _Thread(post: post);
    } else if (loader.hasError) {
      final error = loader.error;
      body = error is ApiException && (error.isNotFound || error.isForbidden)
          ? EmptyView(
              icon: Icons.hide_source_outlined,
              title: error.isNotFound
                  ? 'This post was deleted'
                  : "You can't see this post",
              message: error.isForbidden ? error.message : null,
            )
          : ErrorView(
              error: error,
              onRetry: () => ref.invalidate(postLoaderProvider(postId)),
            );
    } else if (loader.isLoading) {
      body = const LoadingView();
    } else {
      // Loaded once, then deleted while open.
      body = const EmptyView(
        icon: Icons.hide_source_outlined,
        title: 'This post was deleted',
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(post?.isReply == true ? 'Reply' : 'Post')),
      body: body,
      bottomNavigationBar: post == null ? null : _ReplyBar(post: post),
    );
  }
}

class _Thread extends ConsumerWidget {
  final Post post;

  const _Thread({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replies = repliesProvider(post.id);
    final ancestors = post.isReply
        ? ref.watch(threadProvider(post.id)).valueOrNull ?? const <String>[]
        : const <String>[];

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in ancestors)
          PostCard(postId: id, threadLine: true, showReplyingTo: false),
        _FocusedPost(post: post),
        const Divider(),
        if (post.replyCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              plural(post.replyCount, 'reply', 'replies'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );

    return PagedListView<String>(
      value: ref.watch(replies),
      header: header,
      onRefresh: () async {
        await ref.read(postStoreProvider.notifier).fetch(post.id);
        await ref.read(replies.notifier).refresh();
      },
      onLoadMore: () => ref.read(replies.notifier).loadMore(),
      empty: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No replies yet',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted),
        ),
      ),
      separated: false,
      itemBuilder: (context, id, _) => PostCard(
        key: ValueKey(id),
        postId: id,
        showReplyingTo: false,
        divider: true,
      ),
    );
  }
}

/// The opened post, larger and with its full text.
class _FocusedPost extends StatelessWidget {
  final Post post;

  const _FocusedPost({required this.post});

  @override
  Widget build(BuildContext context) {
    final author = post.author;
    final anonymous = post.anonymous || author == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          anonymous
              ? const Avatar.anonymous(size: 44)
              : Avatar(
                  url: author.avatarUrl,
                  name: author.displayName,
                  size: 44,
                  onTap: () => push(context, ProfileScreen(userId: author.id)),
                ),
          const SizedBox(width: 12),
          Expanded(child: PostBody(post: post, large: true)),
        ],
      ),
    );
  }
}

class _ReplyBar extends ConsumerWidget {
  final Post post;

  const _ReplyBar({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.hairline, width: 0.5)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => pushModal(context, ComposerScreen(replyTo: post)),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: context.subtle,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                if (me != null)
                  Avatar(url: me.avatarUrl, name: me.displayName, size: 32),
                const SizedBox(width: 10),
                Text(
                  post.author != null && !post.anonymous
                      ? 'Reply to ${post.author!.displayName}...'
                      : 'Write a reply...',
                  style: TextStyle(color: context.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
