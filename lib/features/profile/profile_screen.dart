import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/repositories/posts_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_actions.dart';
import 'package:zic_flutter/features/friends/friend_actions.dart';
import 'package:zic_flutter/features/friends/friends_screens.dart';
import 'package:zic_flutter/features/posts/widgets/post_list.dart';
import 'package:zic_flutter/features/profile/edit_profile_screen.dart';
import 'package:zic_flutter/features/profile/profile_providers.dart';
import 'package:zic_flutter/features/settings/settings_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Anyone's profile, including the signed-in user's (also used as the
/// Profile tab).
class ProfileScreen extends ConsumerWidget {
  final String userId;

  const ProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const Scaffold();
    if (me.id == userId) {
      return _ProfileView(profile: profileFromMe(me), relationship: Relationship.self);
    }

    final value = ref.watch(profileProvider(userId));
    final profile = value.valueOrNull;
    if (profile != null) {
      return _ProfileView(
        profile: profile,
        // The account is the freshest source (updated after every action).
        relationship: relationshipFor(me, userId),
      );
    }

    final error = value.error;
    return Scaffold(
      appBar: AppBar(),
      body: value.hasError
          ? error is ApiException && error.isNotFound
                ? const EmptyView(
                    icon: Icons.person_off_outlined,
                    title: 'User not found',
                    message: "This account doesn't exist or isn't available.",
                  )
                : ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(profileProvider(userId)),
                  )
          : const LoadingView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  final UserProfile profile;
  final Relationship relationship;

  const _ProfileView({required this.profile, required this.relationship});

  bool get _isSelf => relationship == Relationship.self;

  @override
  Widget build(BuildContext context) {
    final appBar = AppBar(
      title: Text('@${profile.username}', style: const TextStyle(fontSize: 17)),
      actions: [
        if (_isSelf)
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => push(context, const SettingsScreen()),
          )
        else
          IconButton(
            tooltip: 'More',
            icon: const Icon(Icons.more_horiz),
            onPressed: () => showActions(context, [
              if (relationship == Relationship.blocked)
                SheetAction(
                  icon: Icons.lock_open_outlined,
                  label: 'Unblock',
                  onTap: () => confirmUnblock(context, profile),
                )
              else
                SheetAction(
                  icon: Icons.block,
                  label: 'Block',
                  destructive: true,
                  onTap: () => confirmBlock(context, profile),
                ),
            ]),
          ),
        const SizedBox(width: 4),
      ],
    );

    if (relationship == Relationship.blocked) {
      return Scaffold(
        appBar: appBar,
        body: ListView(
          children: [
            _Identity(profile: profile),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Column(
                children: [
                  Icon(Icons.block, size: 36, color: context.muted),
                  const SizedBox(height: 12),
                  const Text(
                    'You blocked this account',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "You won't see each other's posts or messages.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 16),
                  _UnblockButton(user: profile),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: DefaultTabController(
        length: 3,
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: _Header(profile: profile, relationship: relationship),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                TabBar(
                  indicatorSize: TabBarIndicatorSize.tab,
                  tabs: const [
                    Tab(text: 'Posts'),
                    Tab(text: 'Replies'),
                    Tab(text: 'Media'),
                  ],
                ),
                context.background,
              ),
            ),
          ],
          body: TabBarView(
            children: [
              for (final filter in ProfileFilter.values)
                _PostsTab(
                  key: PageStorageKey('${profile.id}-${filter.name}'),
                  userId: profile.id,
                  filter: filter,
                  isSelf: _isSelf,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ── Header ── */

class _Identity extends StatelessWidget {
  final UserProfile profile;

  const _Identity({required this.profile});

  @override
  Widget build(BuildContext context) {
    final url = profile.avatarUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '@${profile.username}',
                  style: TextStyle(color: context.muted, fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Avatar(
            url: url,
            name: profile.displayName,
            size: 80,
            onTap: url == null || url.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    PageRouteBuilder<void>(
                      opaque: false,
                      pageBuilder: (_, _, _) => _AvatarViewer(url: url),
                      transitionsBuilder: (_, animation, _, child) =>
                          FadeTransition(opacity: animation, child: child),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final UserProfile profile;
  final Relationship relationship;

  const _Header({required this.profile, required this.relationship});

  @override
  Widget build(BuildContext context) {
    final isSelf = relationship == Relationship.self;
    final muted = TextStyle(color: context.muted, fontSize: 13);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Identity(profile: profile),
        if (profile.bio.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              profile.bio.trim(),
              style: const TextStyle(fontSize: 14.5, height: 1.4),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => push(
                  context,
                  FriendsListScreen(
                    userId: profile.id,
                    title: isSelf
                        ? 'Your friends'
                        : "${profile.displayName}'s friends",
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: compactCount(profile.friendCount),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.foreground,
                        ),
                      ),
                      TextSpan(
                        text: profile.friendCount == 1 ? ' friend' : ' friends',
                      ),
                    ],
                  ),
                  style: muted.copyWith(fontSize: 14),
                ),
              ),
              if (!isSelf && profile.mutualFriendCount > 0) ...[
                Text('·', style: muted),
                Text('${profile.mutualFriendCount} mutual', style: muted),
              ],
              Text('·', style: muted),
              Text(
                'Joined ${DateFormat('MMMM y').format(profile.createdAt)}',
                style: muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: isSelf
              ? AppButton(
                  label: 'Edit profile',
                  variant: ButtonVariant.outlined,
                  compact: true,
                  expand: true,
                  onPressed: () =>
                      pushModal(context, const EditProfileScreen()),
                )
              : _RelationshipActions(
                  profile: profile,
                  relationship: relationship,
                ),
        ),
        if (isSelf) ...[
          const SizedBox(height: 4),
          const FriendRequestsEntry(),
        ] else
          const SizedBox(height: 12),
      ],
    );
  }
}

class _RelationshipActions extends ConsumerStatefulWidget {
  final UserProfile profile;
  final Relationship relationship;

  const _RelationshipActions({
    required this.profile,
    required this.relationship,
  });

  @override
  ConsumerState<_RelationshipActions> createState() =>
      _RelationshipActionsState();
}

class _RelationshipActionsState extends ConsumerState<_RelationshipActions> {
  FriendAction? _busy;
  bool _opening = false;

  UserProfile get _user => widget.profile;

  Future<void> _run(Future<void> Function() action, FriendAction kind) async {
    setState(() => _busy = kind);
    await action();
    if (mounted) setState(() => _busy = null);
  }

  void _act(FriendAction action) => _run(
    () => performFriendAction(context, _user.id, action),
    action,
  );

  Future<void> _message() async {
    setState(() => _opening = true);
    try {
      await openPrivateChat(context, ref, _user.id);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _cancelRequest() async {
    final ok = await confirm(
      context,
      title: 'Cancel friend request?',
      confirmLabel: 'Cancel request',
      destructive: true,
    );
    if (ok && mounted) _act(FriendAction.cancel);
  }

  void _friendMenu() => showActions(context, [
    SheetAction(
      icon: Icons.chat_bubble_outline,
      label: 'Message',
      onTap: _message,
    ),
    SheetAction(
      icon: Icons.person_remove_outlined,
      label: 'Unfriend',
      destructive: true,
      onTap: () =>
          _run(() => confirmUnfriend(context, _user), FriendAction.unfriend),
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    final busy = _busy != null;
    Widget expanded(Widget child) => Expanded(child: child);

    return switch (widget.relationship) {
      Relationship.none => AppButton(
        label: 'Add friend',
        icon: Icons.person_add_alt_1,
        compact: true,
        expand: true,
        loading: _busy == FriendAction.send,
        onPressed: () => _act(FriendAction.send),
      ),
      Relationship.outgoingRequest => AppButton(
        label: 'Requested',
        icon: Icons.schedule,
        variant: ButtonVariant.outlined,
        compact: true,
        expand: true,
        loading: _busy == FriendAction.cancel,
        onPressed: _cancelRequest,
      ),
      Relationship.incomingRequest => Row(
        children: [
          expanded(
            AppButton(
              label: 'Accept',
              compact: true,
              loading: _busy == FriendAction.accept,
              onPressed: busy ? null : () => _act(FriendAction.accept),
            ),
          ),
          const SizedBox(width: 8),
          expanded(
            AppButton(
              label: 'Decline',
              variant: ButtonVariant.outlined,
              compact: true,
              loading: _busy == FriendAction.decline,
              onPressed: busy ? null : () => _act(FriendAction.decline),
            ),
          ),
        ],
      ),
      Relationship.friends => Row(
        children: [
          expanded(
            AppButton(
              label: 'Friends',
              icon: Icons.check,
              variant: ButtonVariant.outlined,
              compact: true,
              loading: busy,
              onPressed: _friendMenu,
            ),
          ),
          const SizedBox(width: 8),
          expanded(
            AppButton(
              label: 'Message',
              variant: ButtonVariant.outlined,
              compact: true,
              loading: _opening,
              onPressed: _message,
            ),
          ),
        ],
      ),
      Relationship.blocked || Relationship.self => const SizedBox.shrink(),
    };
  }
}

class _UnblockButton extends StatefulWidget {
  final UserSummary user;

  const _UnblockButton({required this.user});

  @override
  State<_UnblockButton> createState() => _UnblockButtonState();
}

class _UnblockButtonState extends State<_UnblockButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => AppButton(
    label: 'Unblock',
    variant: ButtonVariant.outlined,
    compact: true,
    loading: _busy,
    onPressed: () async {
      setState(() => _busy = true);
      await confirmUnblock(context, widget.user);
      if (mounted) setState(() => _busy = false);
    },
  );
}

/* ── Tabs ── */

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color background;

  const _TabBarDelegate(this.tabBar, this.background);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(color: background, child: tabBar);

  @override
  bool shouldRebuild(_TabBarDelegate old) =>
      old.tabBar != tabBar || old.background != background;
}

class _PostsTab extends StatefulWidget {
  final String userId;
  final ProfileFilter filter;
  final bool isSelf;

  const _PostsTab({
    super.key,
    required this.userId,
    required this.filter,
    required this.isSelf,
  });

  @override
  State<_PostsTab> createState() => _PostsTabState();
}

class _PostsTabState extends State<_PostsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = userPostsProvider((
      userId: widget.userId,
      filter: widget.filter,
    ));
    final (icon, title) = switch (widget.filter) {
      ProfileFilter.posts => (Icons.article_outlined, 'No posts yet'),
      ProfileFilter.replies => (Icons.reply_outlined, 'No replies yet'),
      ProfileFilter.media => (Icons.photo_library_outlined, 'No media yet'),
    };
    return PostList(
      value: provider,
      notifier: provider.notifier,
      showReplyingTo: widget.filter == ProfileFilter.replies,
      empty: EmptyView(
        icon: icon,
        title: title,
        message: widget.isSelf && widget.filter == ProfileFilter.posts
            ? 'Share something with your friends.'
            : null,
      ),
    );
  }
}

/* ── Avatar viewer ── */

class _AvatarViewer extends StatelessWidget {
  final String url;

  const _AvatarViewer({required this.url});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      leading: const CloseButton(),
    ),
    extendBodyBehindAppBar: true,
    body: GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: PhotoView(
        imageProvider: CachedNetworkImageProvider(url),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 3,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      ),
    ),
  );
}
