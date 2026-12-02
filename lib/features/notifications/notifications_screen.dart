import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/notification.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_room_screen.dart';
import 'package:zic_flutter/features/communities/community_screen.dart';
import 'package:zic_flutter/features/friends/friend_actions.dart';
import 'package:zic_flutter/features/notifications/notifications_providers.dart';
import 'package:zic_flutter/features/posts/post_detail_screen.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/paged_list.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return const Scaffold();
    final provider = notificationsProvider(userId);
    final value = ref.watch(provider);
    final unread = ref.watch(notificationsUnreadCountProvider);
    final anyUnread =
        unread > 0 || (value.valueOrNull?.items.any((n) => !n.read) ?? false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (anyUnread)
            TextButton(
              onPressed: () => runGuarded(
                context,
                () => ref.read(provider.notifier).markAllRead(),
              ),
              child: Text(
                'Mark all read',
                style: TextStyle(color: context.foreground),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: PagedListView<AppNotification>(
        value: value,
        onRefresh: () => ref.read(provider.notifier).refresh(),
        onLoadMore: () => ref.read(provider.notifier).loadMore(),
        empty: const EmptyView(
          icon: Icons.notifications_none,
          title: 'No notifications yet',
          message: 'Friend requests, replies and likes show up here.',
        ),
        itemBuilder: (context, n, _) => Dismissible(
          key: ValueKey(n.id),
          direction: DismissDirection.endToStart,
          background: Container(
            color: AppColors.danger,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          onDismissed: (_) =>
              runGuarded(context, () => ref.read(provider.notifier).delete(n.id)),
          child: _NotificationRow(
            notification: n,
            onTap: () => _open(context, ref, n),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, AppNotification n) {
    final userId = ref.read(sessionUserIdProvider);
    if (userId != null) {
      ref.read(notificationsProvider(userId).notifier).markRead(n.id);
    }
    final Widget? target = switch (n.type) {
      NotificationType.friendRequest || NotificationType.friendAccepted =>
        n.actor == null ? null : ProfileScreen(userId: n.actor!.id),
      NotificationType.postReply ||
      NotificationType.postLike ||
      NotificationType.postMention =>
        n.post == null ? null : PostDetailScreen(postId: n.post!.id),
      NotificationType.communityJoinRequest ||
      NotificationType.communityRequestAccepted ||
      NotificationType.communityInvite =>
        n.community == null
            ? null
            : CommunityScreen(communityId: n.community!.id),
      NotificationType.roomInvite =>
        n.room == null ? null : ChatRoomScreen(roomId: n.room!.id),
      NotificationType.unknown => null,
    };
    if (target != null) push(context, target);
  }
}

class _NotificationRow extends ConsumerWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationRow({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    final actor = n.actor;
    final pendingRequest =
        n.type == NotificationType.friendRequest &&
        actor != null &&
        ref.watch(
          meProvider.select(
            (me) => me?.incomingRequestIds.contains(actor.id) ?? false,
          ),
        );
    final snippet = n.post?.caption.trim() ?? '';

    final Widget avatar = actor != null
        ? Avatar(url: actor.avatarUrl, name: actor.displayName, size: 44)
        : const Avatar.anonymous(size: 44);

    return InkWell(
      onTap: onTap,
      child: Container(
        color: n.read ? null : AppColors.accent.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: context.foreground,
                      ),
                      children: [
                        TextSpan(
                          text: actor?.displayName ?? 'Someone',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: ' ${n.text}'),
                        TextSpan(
                          text: '  ${timeAgo(n.createdAt)}',
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  if (snippet.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ],
                  if (pendingRequest) ...[
                    const SizedBox(height: 8),
                    _RequestButtons(
                      userId: actor.id,
                      onDone: () {
                        final userId = ref.read(sessionUserIdProvider);
                        if (userId != null) {
                          ref
                              .read(notificationsProvider(userId).notifier)
                              .markRead(n.id);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox.square(
                dimension: 8,
                child: n.read
                    ? null
                    : const DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestButtons extends StatefulWidget {
  final String userId;
  final VoidCallback onDone;

  const _RequestButtons({required this.userId, required this.onDone});

  @override
  State<_RequestButtons> createState() => _RequestButtonsState();
}

class _RequestButtonsState extends State<_RequestButtons> {
  FriendAction? _busy;

  Future<void> _run(FriendAction action) async {
    // Answering the request reads the notification. Done first: once the
    // account refreshes these buttons disappear.
    widget.onDone();
    setState(() => _busy = action);
    await performFriendAction(context, widget.userId, action);
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppButton(
        label: 'Accept',
        compact: true,
        loading: _busy == FriendAction.accept,
        onPressed: _busy == null ? () => _run(FriendAction.accept) : null,
      ),
      const SizedBox(width: 8),
      AppButton(
        label: 'Decline',
        compact: true,
        variant: ButtonVariant.outlined,
        loading: _busy == FriendAction.decline,
        onPressed: _busy == null ? () => _run(FriendAction.decline) : null,
      ),
    ],
  );
}
