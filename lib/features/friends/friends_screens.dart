import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/friends/friend_actions.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/* ── Providers ── */

final friendsOfProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, String>((ref, userId) {
      ref.watch(sessionUserIdProvider);
      return ref.read(usersRepositoryProvider).friendsOf(userId);
    });

/// Received requests. Re-fetched when the number of pending requests on the
/// account changes (e.g. a new request arrives and the account is refreshed).
final incomingRequestsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) {
      ref.watch(meProvider.select((me) => me?.incomingRequestIds.length));
      return ref.read(usersRepositoryProvider).incomingRequests();
    });

final outgoingRequestsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) {
      ref.watch(sessionUserIdProvider);
      return ref.read(usersRepositoryProvider).outgoingRequests();
    });

/* ── Friends list ── */

/// Anyone's friends.
class FriendsListScreen extends ConsumerWidget {
  final String userId;
  final String? title;

  const FriendsListScreen({super.key, required this.userId, this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final value = ref.watch(friendsOfProvider(userId));
    final isMe = me?.id == userId;

    Future<void> refresh() async {
      try {
        ref.invalidate(friendsOfProvider(userId));
        await ref.read(friendsOfProvider(userId).future);
      } catch (_) {}
    }

    return Scaffold(
      appBar: AppBar(title: Text(title ?? 'Friends')),
      body: AsyncBody<List<UserProfile>>(
        value: value,
        onRetry: () => ref.invalidate(friendsOfProvider(userId)),
        builder: (friends) {
          // On my own list, drop people I just unfriended.
          final list = isMe && me != null
              ? friends.where((f) => me.friendIds.contains(f.id)).toList()
              : friends;
          if (list.isEmpty) {
            return RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  EmptyView(
                    icon: Icons.people_outline,
                    title: 'No friends yet',
                    message: isMe
                        ? 'Find people you know with search.'
                        : null,
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final user = list[i];
                return UserTile(
                  key: ValueKey(user.id),
                  user: user,
                  subtitle: !isMe && user.mutualFriendCount > 0
                      ? '@${user.username} · ${user.mutualFriendCount} mutual'
                      : null,
                  trailing: FriendButton(user: user),
                  onTap: () => push(context, ProfileScreen(userId: user.id)),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/* ── Friend requests ── */

class FriendRequestsScreen extends ConsumerWidget {
  const FriendRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incoming = ref.watch(
      meProvider.select((me) => me?.incomingRequestIds.length ?? 0),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Friend requests'),
          bottom: TabBar(
            tabs: [
              Tab(text: incoming > 0 ? 'Received ($incoming)' : 'Received'),
              const Tab(text: 'Sent'),
            ],
          ),
        ),
        body: const TabBarView(children: [_Received(), _Sent()]),
      ),
    );
  }
}

class _Received extends ConsumerWidget {
  const _Received();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return _RequestList(
      value: ref.watch(incomingRequestsProvider),
      onRefresh: () => ref.refresh(incomingRequestsProvider.future),
      onRetry: () => ref.invalidate(incomingRequestsProvider),
      // Hide requests already handled (the account is refreshed after each).
      visible: (u) => me?.incomingRequestIds.contains(u.id) ?? false,
      empty: const EmptyView(
        icon: Icons.person_add_alt_outlined,
        title: 'No friend requests',
        message: 'Requests people send you show up here.',
      ),
      trailing: (u) => _IncomingActions(user: u),
    );
  }
}

class _Sent extends ConsumerWidget {
  const _Sent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return _RequestList(
      value: ref.watch(outgoingRequestsProvider),
      onRefresh: () => ref.refresh(outgoingRequestsProvider.future),
      onRetry: () => ref.invalidate(outgoingRequestsProvider),
      visible: (u) => me?.outgoingRequestIds.contains(u.id) ?? false,
      empty: const EmptyView(
        icon: Icons.outgoing_mail,
        title: 'No pending requests',
        message: "Requests you send appear here until they're answered.",
      ),
      trailing: (u) => _CancelRequest(user: u),
    );
  }
}

class _RequestList extends StatelessWidget {
  final AsyncValue<List<UserProfile>> value;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final bool Function(UserProfile user) visible;
  final Widget empty;
  final Widget Function(UserProfile user) trailing;

  const _RequestList({
    required this.value,
    required this.onRefresh,
    required this.onRetry,
    required this.visible,
    required this.empty,
    required this.trailing,
  });

  Future<void> _refresh() async {
    try {
      await onRefresh();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => AsyncBody<List<UserProfile>>(
    value: value,
    onRetry: onRetry,
    builder: (users) {
      final list = users.where(visible).toList();
      return RefreshIndicator(
        onRefresh: _refresh,
        child: list.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [empty],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final user = list[i];
                  return UserTile(
                    key: ValueKey(user.id),
                    user: user,
                    subtitle: user.mutualFriendCount > 0
                        ? plural(user.mutualFriendCount, 'mutual friend')
                        : null,
                    trailing: trailing(user),
                    onTap: () =>
                        push(context, ProfileScreen(userId: user.id)),
                  );
                },
              ),
      );
    },
  );
}

class _IncomingActions extends StatefulWidget {
  final UserSummary user;

  const _IncomingActions({required this.user});

  @override
  State<_IncomingActions> createState() => _IncomingActionsState();
}

class _IncomingActionsState extends State<_IncomingActions> {
  FriendAction? _busy;

  Future<void> _run(FriendAction action) async {
    setState(() => _busy = action);
    await performFriendAction(context, widget.user.id, action);
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppButton(
        label: 'Accept',
        compact: true,
        loading: _busy == FriendAction.accept,
        onPressed: _busy == null ? () => _run(FriendAction.accept) : null,
      ),
      const SizedBox(width: 6),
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

class _CancelRequest extends StatefulWidget {
  final UserSummary user;

  const _CancelRequest({required this.user});

  @override
  State<_CancelRequest> createState() => _CancelRequestState();
}

class _CancelRequestState extends State<_CancelRequest> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => AppButton(
    label: 'Cancel',
    compact: true,
    variant: ButtonVariant.outlined,
    loading: _busy,
    onPressed: () async {
      setState(() => _busy = true);
      await performFriendAction(context, widget.user.id, FriendAction.cancel);
      if (mounted) setState(() => _busy = false);
    },
  );
}

/// "Friend requests" row on the own profile, with the pending count.
class FriendRequestsEntry extends ConsumerWidget {
  const FriendRequestsEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      meProvider.select((me) => me?.incomingRequestIds.length ?? 0),
    );
    return ListTile(
      dense: true,
      leading: Icon(Icons.person_add_alt_1_outlined, color: context.foreground),
      title: const Text(
        'Friend requests',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Icon(Icons.chevron_right, color: context.muted),
        ],
      ),
      onTap: () => push(context, const FriendRequestsScreen()),
    );
  }
}
