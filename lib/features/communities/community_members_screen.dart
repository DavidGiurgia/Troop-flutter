import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/communities/invite_friends_screen.dart';
import 'package:zic_flutter/features/communities/widgets/community_widgets.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Members with their roles. Admins can remove members; the creator can
/// also promote and demote admins.
class CommunityMembersScreen extends ConsumerWidget {
  final String communityId;

  const CommunityMembersScreen({super.key, required this.communityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final community = ref.watch(communityProvider(communityId)).valueOrNull;
    final members = ref.watch(communityMembersProvider(communityId));
    final meId = ref.watch(sessionUserIdProvider);
    final myRole = community?.myRole ?? CommunityRole.none;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          members.hasValue
              ? 'Members (${members.requireValue.length})'
              : 'Members',
        ),
        actions: [
          if (myRole.isMember)
            IconButton(
              tooltip: 'Invite friends',
              icon: const Icon(Icons.person_add_alt_outlined),
              onPressed: () =>
                  push(context, InviteFriendsScreen(communityId: communityId)),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: AsyncBody<List<CommunityMember>>(
        value: members,
        onRetry: () => ref.invalidate(communityMembersProvider(communityId)),
        builder: (list) {
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.group_outlined,
              title: 'No members',
            );
          }
          // Creator first, then admins, then everyone else (stable).
          int rank(CommunityRole r) => switch (r) {
            CommunityRole.creator => 0,
            CommunityRole.admin => 1,
            _ => 2,
          };
          final sorted = [...list]
            ..sort((a, b) => rank(a.role).compareTo(rank(b.role)));
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(communityMembersProvider(communityId));
              await ref.read(communityMembersProvider(communityId).future);
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: sorted.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) => _MemberTile(
                key: ValueKey(sorted[i].id),
                communityId: communityId,
                member: sorted[i],
                myRole: myRole,
                isMe: sorted[i].id == meId,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MemberTile extends ConsumerStatefulWidget {
  final String communityId;
  final CommunityMember member;
  final CommunityRole myRole;
  final bool isMe;

  const _MemberTile({
    super.key,
    required this.communityId,
    required this.member,
    required this.myRole,
    required this.isMe,
  });

  @override
  ConsumerState<_MemberTile> createState() => _MemberTileState();
}

class _MemberTileState extends ConsumerState<_MemberTile> {
  bool _busy = false;

  CommunityMember get m => widget.member;

  bool get _isCreator => widget.myRole == CommunityRole.creator;

  bool get _canRemove =>
      !widget.isMe &&
      m.role != CommunityRole.creator &&
      (_isCreator || (widget.myRole.isAdmin && m.role == CommunityRole.member));

  bool get _canChangeAdmin =>
      _isCreator && !widget.isMe && m.role != CommunityRole.creator;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    final ok = await runGuarded(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) showToast(context, done);
  }

  void _menu() {
    final actions = ref.read(communityActionsProvider);
    final id = widget.communityId;
    showActions(context, [
      SheetAction(
        icon: Icons.person_outline,
        label: 'View profile',
        onTap: () => push(context, ProfileScreen(userId: m.id)),
      ),
      if (_canChangeAdmin)
        m.role == CommunityRole.admin
            ? SheetAction(
                icon: Icons.remove_moderator_outlined,
                label: 'Remove admin',
                onTap: () => _run(
                  () => actions.setAdmin(id, m.id, false),
                  '${m.displayName} is no longer an admin',
                ),
              )
            : SheetAction(
                icon: Icons.add_moderator_outlined,
                label: 'Make admin',
                onTap: () => _run(
                  () => actions.setAdmin(id, m.id, true),
                  '${m.displayName} is now an admin',
                ),
              ),
      if (_canRemove)
        SheetAction(
          icon: Icons.person_remove_outlined,
          label: 'Remove from community',
          destructive: true,
          onTap: () async {
            final ok = await confirm(
              context,
              title: 'Remove ${m.displayName}?',
              confirmLabel: 'Remove',
              destructive: true,
            );
            if (ok && mounted) {
              _run(
                () => actions.removeMember(id, m.id),
                '${m.displayName} was removed',
              );
            }
          },
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final label = roleLabel(m.role);
    final manageable = _canRemove || _canChangeAdmin;
    return UserTile(
      user: m,
      subtitle: widget.isMe ? '@${m.username} · You' : null,
      onTap: () => push(context, ProfileScreen(userId: m.id)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.role.isAdmin)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: m.role == CommunityRole.creator
                      ? AppColors.accent
                      : context.hairline,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: m.role == CommunityRole.creator
                      ? AppColors.accent
                      : context.foreground,
                ),
              ),
            ),
          if (manageable)
            _busy
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.more_horiz),
                    onPressed: _menu,
                  ),
        ],
      ),
    );
  }
}
