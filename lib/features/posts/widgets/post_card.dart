import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/communities/community_screen.dart';
import 'package:zic_flutter/features/posts/composer_screen.dart';
import 'package:zic_flutter/features/posts/post_detail_screen.dart';
import 'package:zic_flutter/features/posts/widgets/link_card.dart';
import 'package:zic_flutter/features/posts/widgets/poll_view.dart';
import 'package:zic_flutter/features/posts/widgets/post_media.dart';
import 'package:zic_flutter/features/posts/widgets/rich_caption.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

/// A post in a list. Reads the post from the store by id, so likes, votes
/// and edits made anywhere show up here. Renders nothing once deleted.
class PostCard extends ConsumerWidget {
  final String postId;

  /// Hides the community chip (inside the community itself).
  final bool showCommunity;

  /// Shows "Replying to @x" for replies outside their thread.
  final bool showReplyingTo;

  /// Draws a thread line under the avatar (ancestors in a thread).
  final bool threadLine;

  /// Tapping opens the post detail.
  final bool openOnTap;

  /// Draws a divider below (in lists), so a deleted post leaves no gap.
  final bool divider;

  const PostCard({
    super.key,
    required this.postId,
    this.showCommunity = true,
    this.showReplyingTo = true,
    this.threadLine = false,
    this.openOnTap = true,
    this.divider = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = ref.watch(postProvider(postId));
    if (post == null) return const SizedBox.shrink();

    final card = InkWell(
      onTap: openOnTap
          ? () => push(context, PostDetailScreen(postId: post.id))
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
        // A Stack, not IntrinsicHeight: captions use LayoutBuilder and media
        // use PageView, neither of which supports intrinsic sizing.
        child: Stack(
          children: [
            if (threadLine)
              Positioned(
                left: _PostAvatar.size / 2 - 1,
                top: _PostAvatar.size + 6,
                bottom: 0,
                child: Container(width: 2, color: context.hairline),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PostAvatar(post: post),
                const SizedBox(width: 12),
                Expanded(
                  child: PostBody(
                    post: post,
                    showCommunity: showCommunity,
                    showReplyingTo: showReplyingTo,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (!divider) return card;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [card, const Divider()],
    );
  }
}

class _PostAvatar extends StatelessWidget {
  final Post post;
  const _PostAvatar({required this.post});

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    final author = post.author;
    if (author == null) return Avatar.anonymous(size: size);
    return Avatar(
      url: post.anonymous ? null : author.avatarUrl,
      name: author.displayName,
      anonymous: post.anonymous,
      size: size,
      onTap: () => push(context, ProfileScreen(userId: author.id)),
    );
  }
}

/// Header, content and actions of a post (everything right of the avatar).
class PostBody extends ConsumerWidget {
  final Post post;
  final bool showCommunity;
  final bool showReplyingTo;
  final bool large;

  const PostBody({
    super.key,
    required this.post,
    this.showCommunity = true,
    this.showReplyingTo = true,
    this.large = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCaption = post.caption.trim().isNotEmpty;
    final gap = SizedBox(height: hasCaption ? 10 : 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(post: post, showCommunity: showCommunity),
        if (showReplyingTo && post.replyingTo != null)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              post.replyingTo!.username != null
                  ? 'Replying to @${post.replyingTo!.username}'
                  : 'Replying to an anonymous post',
              style: TextStyle(color: context.muted, fontSize: 13),
            ),
          ),
        if (hasCaption) ...[
          const SizedBox(height: 4),
          RichCaption(
            post.caption,
            fontSize: large ? 17 : 15,
            maxLines: large ? null : 8,
          ),
        ],
        if (post.type == PostType.media && post.media.isNotEmpty) ...[
          gap,
          PostMedia(media: post.media),
        ],
        if (post.type == PostType.poll && post.poll != null) ...[
          gap,
          PollView(post: post),
        ],
        if (post.type == PostType.link && post.link != null) ...[
          gap,
          LinkCard(link: post.link!),
        ],
        _Actions(post: post),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  final Post post;
  final bool showCommunity;

  const _Header({required this.post, required this.showCommunity});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = post.author;
    final name = post.anonymous && !post.isMine
        ? 'Anonymous'
        : (author?.displayName ?? 'Anonymous');
    final community = post.community;

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (post.anonymous && post.isMine)
                        TextSpan(
                          text: '  · anonymous',
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                      TextSpan(
                        text: '  ${timeAgo(post.createdAt)}',
                        style: TextStyle(color: context.muted, fontSize: 13),
                      ),
                      if (post.editedAt != null)
                        TextSpan(
                          text: ' · edited',
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showCommunity && community != null) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: GestureDetector(
                    onTap: () => push(
                      context,
                      CommunityScreen(communityId: community.id),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: context.subtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        community.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          width: 32,
          height: 28,
          child: IconButton(
            padding: EdgeInsets.zero,
            iconSize: 18,
            icon: Icon(Icons.more_horiz, color: context.muted),
            onPressed: () => showPostMenu(context, ref, post),
          ),
        ),
      ],
    );
  }
}

class _Actions extends ConsumerWidget {
  final Post post;

  const _Actions({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          _ActionButton(
            icon: post.likedByMe ? Icons.favorite : Icons.favorite_border,
            color: post.likedByMe ? AppColors.danger : null,
            count: post.likeCount,
            onTap: () => runGuarded(
              context,
              () => ref.read(postStoreProvider.notifier).toggleLike(post.id),
            ),
          ),
          const SizedBox(width: 8),
          _ActionButton(
            icon: Icons.chat_bubble_outline,
            count: post.replyCount,
            onTap: () => pushModal(context, ComposerScreen(replyTo: post)),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final int count;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.count,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color ?? context.foreground),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Text(
              compactCount(count),
              style: TextStyle(fontSize: 13, color: context.muted),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Actions on a post: edit, reveal, delete for your own; copy for any.
Future<void> showPostMenu(BuildContext context, WidgetRef ref, Post post) {
  final store = ref.read(postStoreProvider.notifier);
  return showActions(context, [
    if (post.caption.isNotEmpty)
      SheetAction(
        icon: Icons.copy,
        label: 'Copy text',
        onTap: () {
          Clipboard.setData(ClipboardData(text: post.caption));
          showToast(context, 'Copied');
        },
      ),
    if (post.isMine) ...[
      SheetAction(
        icon: Icons.edit_outlined,
        label: 'Edit text',
        onTap: () => _editCaption(context, ref, post),
      ),
      if (post.anonymous)
        SheetAction(
          icon: Icons.visibility_outlined,
          label: 'Reveal that it was you',
          onTap: () async {
            final ok = await confirm(
              context,
              title: 'Reveal your identity?',
              message:
                  'Everyone who can see this post will see your name. This cannot be undone.',
              confirmLabel: 'Reveal',
            );
            if (ok && context.mounted) {
              runGuarded(context, () => store.reveal(post.id));
            }
          },
        ),
      SheetAction(
        icon: Icons.delete_outline,
        label: 'Delete',
        destructive: true,
        onTap: () async {
          final ok = await confirm(
            context,
            title: 'Delete this post?',
            message: post.replyCount > 0
                ? 'Its replies will be deleted too.'
                : null,
            confirmLabel: 'Delete',
            destructive: true,
          );
          if (ok && context.mounted) {
            runGuarded(context, () => store.delete(post.id));
          }
        },
      ),
    ],
    if (!post.isMine && post.author != null && !post.anonymous)
      SheetAction(
        icon: Icons.person_outline,
        label: 'View profile',
        onTap: () => push(context, ProfileScreen(userId: post.author!.id)),
      ),
  ]);
}

Future<void> _editCaption(
  BuildContext context,
  WidgetRef ref,
  Post post,
) async {
  final controller = TextEditingController(text: post.caption);
  final text = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text(
        'Edit post',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 6,
        minLines: 2,
        maxLength: 2000,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (text == null || text == post.caption || !context.mounted) return;
  await runGuarded(
    context,
    () => ref.read(postStoreProvider.notifier).editCaption(post.id, text),
  );
}
