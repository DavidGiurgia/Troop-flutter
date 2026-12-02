import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/communities/community_editor_screen.dart';
import 'package:zic_flutter/features/communities/community_members_screen.dart';
import 'package:zic_flutter/features/communities/community_requests_screen.dart';
import 'package:zic_flutter/features/communities/invite_friends_screen.dart';
import 'package:zic_flutter/features/communities/widgets/community_widgets.dart';
import 'package:zic_flutter/features/posts/composer_screen.dart';
import 'package:zic_flutter/features/posts/widgets/post_card.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/paged_list.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

class CommunityScreen extends ConsumerWidget {
  final String communityId;

  const CommunityScreen({super.key, required this.communityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(communityProvider(communityId));
    final community = value.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(community?.name ?? ''),
        actions: [
          if (community != null) _MenuButton(community: community),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: community != null && community.canPost
          ? FloatingActionButton.extended(
              heroTag: 'community-$communityId',
              onPressed: () =>
                  pushModal(context, ComposerScreen(communityId: communityId)),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('New post'),
            )
          : null,
      body: AsyncBody<Community>(
        value: value,
        onRetry: () => ref.invalidate(communityProvider(communityId)),
        builder: (c) => _Body(community: c),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  final Community community;

  const _Body({required this.community});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = community.id;
    final header = _Header(community: community);

    Future<void> refreshCommunity() => ref
        .read(communityProvider(id).notifier)
        .reload()
        .catchError((Object e) {
          if (context.mounted) showError(context, e);
        });

    if (!community.canRead) {
      return RefreshIndicator(
        onRefresh: refreshCommunity,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            header,
            const Divider(),
            EmptyView(
              icon: Icons.lock_outline,
              title: 'Join to see posts',
              message: community.myRole == CommunityRole.pending
                  ? 'Your request is waiting for an admin.'
                  : 'Posts in this community are visible to members only.',
            ),
          ],
        ),
      );
    }

    final posts = communityPostsProvider(id);
    return PagedListView<String>(
      value: ref.watch(posts),
      header: Column(children: [header, const Divider()]),
      separated: false,
      onRefresh: () async {
        await Future.wait([
          refreshCommunity(),
          ref.read(posts.notifier).refresh(),
        ]);
      },
      onLoadMore: () => ref.read(posts.notifier).loadMore(),
      empty: EmptyView(
        icon: Icons.forum_outlined,
        title: 'No posts yet',
        message: community.canPost ? null : 'Check back later.',
        action: community.canPost
            ? AppButton(
                label: 'Start the conversation',
                compact: true,
                variant: ButtonVariant.outlined,
                onPressed: () =>
                    pushModal(context, ComposerScreen(communityId: id)),
              )
            : null,
      ),
      itemBuilder: (context, postId, _) => PostCard(
        key: ValueKey(postId),
        postId: postId,
        showCommunity: false,
        divider: true,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Community community;

  const _Header({required this.community});

  @override
  Widget build(BuildContext context) {
    final c = community;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CommunityBanner(url: c.bannerUrl),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: c.canRead
                        ? () => push(
                            context,
                            CommunityMembersScreen(communityId: c.id),
                          )
                        : null,
                    child: Text(
                      plural(c.memberCount, 'member'),
                      style: TextStyle(
                        color: context.foreground,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Text('·', style: TextStyle(color: context.muted)),
                  Icon(
                    c.joinPolicy == JoinPolicy.open
                        ? Icons.public
                        : Icons.lock_outline,
                    size: 14,
                    color: context.muted,
                  ),
                  Text(
                    c.joinPolicy == JoinPolicy.open
                        ? 'Open'
                        : 'Approval needed',
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                  if (c.myRole.isAdmin) ...[
                    Text('·', style: TextStyle(color: context.muted)),
                    Text(
                      roleLabel(c.myRole),
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
              if (c.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  c.description,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ],
              const SizedBox(height: 16),
              _PrimaryActions(community: c),
              if (c.myRole.isAdmin) ...[
                const SizedBox(height: 8),
                _AdminTools(community: c),
              ],
            ],
          ),
        ),
        if (c.rules.isNotEmpty) _Rules(rules: c.rules),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Role-aware Join / Request / Cancel / Accept / Joined button.
class _PrimaryActions extends ConsumerStatefulWidget {
  final Community community;

  const _PrimaryActions({required this.community});

  @override
  ConsumerState<_PrimaryActions> createState() => _PrimaryActionsState();
}

class _PrimaryActionsState extends ConsumerState<_PrimaryActions> {
  bool _busy = false;

  Community get c => widget.community;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await runGuarded(context, action);
    if (mounted) setState(() => _busy = false);
  }

  void _join() => _run(() async {
    final updated = await ref.read(communityActionsProvider).join(c.id);
    if (!mounted) return;
    if (updated.myRole == CommunityRole.pending) {
      showToast(context, 'Request sent');
    } else if (updated.myRole.isMember) {
      showToast(context, 'Welcome to ${updated.name}');
    }
  });

  Future<void> _leave({
    required String title,
    String? message,
    required String label,
  }) async {
    final ok = await confirm(
      context,
      title: title,
      message: message,
      confirmLabel: label,
      destructive: true,
    );
    if (!ok || !mounted) return;
    _run(() => ref.read(communityActionsProvider).leave(c.id));
  }

  void _joinedMenu() {
    showActions(context, [
      SheetAction(
        icon: Icons.person_add_alt_outlined,
        label: 'Invite friends',
        onTap: () => push(context, InviteFriendsScreen(communityId: c.id)),
      ),
      if (c.myRole == CommunityRole.creator)
        SheetAction(
          icon: Icons.delete_outline,
          label: 'Delete community',
          destructive: true,
          onTap: () => deleteCommunity(context, ref, c),
        )
      else
        SheetAction(
          icon: Icons.logout,
          label: 'Leave community',
          destructive: true,
          onTap: () => _leave(
            title: 'Leave ${c.name}?',
            message: c.joinPolicy == JoinPolicy.approval
                ? 'You\'ll need to be approved again to rejoin.'
                : null,
            label: 'Leave',
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return switch (c.myRole) {
      CommunityRole.creator ||
      CommunityRole.admin ||
      CommunityRole.member => AppButton(
        label: 'Joined',
        icon: Icons.check,
        variant: ButtonVariant.outlined,
        expand: true,
        loading: _busy,
        onPressed: _joinedMenu,
      ),
      CommunityRole.pending => AppButton(
        label: 'Cancel request',
        variant: ButtonVariant.outlined,
        expand: true,
        loading: _busy,
        onPressed: () =>
            _leave(title: 'Cancel your request?', label: 'Cancel request'),
      ),
      CommunityRole.invited => Row(
        children: [
          Expanded(
            child: AppButton(
              label: 'Accept invitation',
              loading: _busy,
              onPressed: _join,
            ),
          ),
          const SizedBox(width: 8),
          AppButton(
            label: 'Decline',
            variant: ButtonVariant.outlined,
            onPressed: _busy
                ? null
                : () => _run(
                    () => ref.read(communityActionsProvider).leave(c.id),
                  ),
          ),
        ],
      ),
      CommunityRole.none => AppButton(
        label: c.joinPolicy == JoinPolicy.approval ? 'Request to join' : 'Join',
        expand: true,
        loading: _busy,
        onPressed: _join,
      ),
    };
  }
}

class _AdminTools extends StatelessWidget {
  final Community community;

  const _AdminTools({required this.community});

  @override
  Widget build(BuildContext context) {
    final c = community;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _ToolChip(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onTap: () => openCommunityEditor(context, c),
          ),
          if (c.joinPolicy == JoinPolicy.approval || c.pendingRequestCount > 0)
            _ToolChip(
              icon: Icons.how_to_reg_outlined,
              label: 'Requests',
              count: c.pendingRequestCount,
              onTap: () =>
                  push(context, CommunityRequestsScreen(communityId: c.id)),
            ),
          _ToolChip(
            icon: Icons.person_add_alt_outlined,
            label: 'Invite',
            onTap: () => push(context, InviteFriendsScreen(communityId: c.id)),
          ),
          _ToolChip(
            icon: Icons.group_outlined,
            label: 'Members',
            onTap: () =>
                push(context, CommunityMembersScreen(communityId: c.id)),
          ),
        ],
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  const _ToolChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ActionChip(
      avatar: Icon(icon, size: 18),
      label: count > 0
          ? CountBadge(
              count: count,
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(label),
              ),
            )
          : Text(label),
      onPressed: onTap,
    ),
  );
}

class _Rules extends StatelessWidget {
  final List<String> rules;

  const _Rules({required this.rules});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionLabel('Rules'),
      for (var i = 0; i < rules.length; i++)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  '${i + 1}.',
                  style: TextStyle(
                    color: context.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(rules[i], style: const TextStyle(height: 1.35)),
              ),
            ],
          ),
        ),
    ],
  );
}

class _MenuButton extends ConsumerWidget {
  final Community community;

  const _MenuButton({required this.community});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = community;
    final actions = <SheetAction>[
      if (c.canRead)
        SheetAction(
          icon: Icons.group_outlined,
          label: 'Members',
          onTap: () => push(context, CommunityMembersScreen(communityId: c.id)),
        ),
      if (c.myRole.isMember)
        SheetAction(
          icon: Icons.person_add_alt_outlined,
          label: 'Invite friends',
          onTap: () => push(context, InviteFriendsScreen(communityId: c.id)),
        ),
      if (c.myRole.isAdmin)
        SheetAction(
          icon: Icons.edit_outlined,
          label: 'Edit community',
          onTap: () => openCommunityEditor(context, c),
        ),
      if (c.myRole == CommunityRole.creator)
        SheetAction(
          icon: Icons.delete_outline,
          label: 'Delete community',
          destructive: true,
          onTap: () => deleteCommunity(context, ref, c),
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.more_horiz),
      onPressed: () => showActions(context, actions),
    );
  }
}

/// Opens the editor; leaves the community screen if it was deleted there.
Future<void> openCommunityEditor(BuildContext context, Community c) async {
  final result = await pushModal<Object>(
    context,
    CommunityEditorScreen(community: c),
  );
  if (result == communityDeletedResult && context.mounted) {
    Navigator.pop(context);
  }
}

Future<void> deleteCommunity(
  BuildContext context,
  WidgetRef ref,
  Community c,
) async {
  final ok = await confirm(
    context,
    title: 'Delete ${c.name}?',
    message:
        'All of its posts will be deleted for everyone. This can\'t be undone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final actions = ref.read(communityActionsProvider);
  final done = await runGuarded(context, () => actions.delete(c.id));
  if (done && context.mounted) {
    showToast(context, 'Community deleted');
    Navigator.pop(context);
  }
}
