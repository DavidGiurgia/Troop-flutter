import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/communities/community_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

/// Wide banner image with a neutral placeholder.
class CommunityBanner extends StatelessWidget {
  final String? url;
  final double aspectRatio;
  final BorderRadius borderRadius;

  const CommunityBanner({
    super.key,
    required this.url,
    this.aspectRatio = 16 / 6,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => Container(
      color: context.subtle,
      alignment: Alignment.center,
      child: Icon(Icons.groups_outlined, size: 40, color: context.hairline),
    );
    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: url == null || url!.isEmpty
            ? placeholder()
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(color: context.subtle),
                errorWidget: (_, _, _) => placeholder(),
              ),
      ),
    );
  }
}

/// Small square thumbnail of a community's banner (initials fallback).
class CommunityThumb extends StatelessWidget {
  final Community community;
  final double size;

  const CommunityThumb({super.key, required this.community, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final url = community.bannerUrl;
    final initials = community.name.trim().isEmpty
        ? '?'
        : community.name.trim()[0].toUpperCase();
    Widget fallback() => Container(
      color: context.subtle,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * 0.4,
          fontWeight: FontWeight.w600,
          color: context.muted,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.25),
      child: SizedBox.square(
        dimension: size,
        child: url == null || url.isEmpty
            ? fallback()
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: (size * 3).round(),
                placeholder: (_, _) => Container(color: context.subtle),
                errorWidget: (_, _, _) => fallback(),
              ),
      ),
    );
  }
}

String roleLabel(CommunityRole role) => switch (role) {
  CommunityRole.creator => 'Creator',
  CommunityRole.admin => 'Admin',
  CommunityRole.member => 'Member',
  CommunityRole.pending => 'Requested',
  CommunityRole.invited => 'Invited',
  CommunityRole.none => '',
};

/// A community row: thumbnail, name, member count, policy hint and an
/// optional membership button.
class CommunityTile extends ConsumerWidget {
  final Community community;
  final bool showMembership;
  final Widget? trailing;

  const CommunityTile({
    super.key,
    required this.community,
    this.showMembership = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c =
        ref.watch(communityPatchesProvider.select((m) => m[community.id])) ??
        community;
    final hints = [
      plural(c.memberCount, 'member'),
      if (c.joinPolicy == JoinPolicy.approval && !c.myRole.isMember)
        'Approval needed',
      if (c.myRole.isAdmin) roleLabel(c.myRole),
    ];
    return ListTile(
      onTap: () => push(context, CommunityScreen(communityId: c.id)),
      leading: CommunityThumb(community: c),
      title: Text(
        c.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        hints.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: context.muted, fontSize: 13),
      ),
      trailing:
          trailing ?? (showMembership ? MembershipButton(community: c) : null),
    );
  }
}

/// Compact Join / Request / Requested / Accept / Joined button for lists.
class MembershipButton extends ConsumerStatefulWidget {
  final Community community;

  const MembershipButton({super.key, required this.community});

  @override
  ConsumerState<MembershipButton> createState() => _MembershipButtonState();
}

class _MembershipButtonState extends ConsumerState<MembershipButton> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await runGuarded(context, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.community;
    final actions = ref.read(communityActionsProvider);
    final (
      String label,
      ButtonVariant variant,
      VoidCallback onTap,
    ) = switch (c.myRole) {
      CommunityRole.creator || CommunityRole.admin || CommunityRole.member => (
        'Joined',
        ButtonVariant.outlined,
        () => push(context, CommunityScreen(communityId: c.id)),
      ),
      CommunityRole.pending => (
        'Requested',
        ButtonVariant.outlined,
        () async {
          final ok = await confirm(
            context,
            title: 'Cancel your request?',
            confirmLabel: 'Cancel request',
            destructive: true,
          );
          if (ok && mounted) _run(() => actions.leave(c.id));
        },
      ),
      CommunityRole.invited => (
        'Accept',
        ButtonVariant.filled,
        () => _run(() => actions.join(c.id)),
      ),
      CommunityRole.none => (
        c.joinPolicy == JoinPolicy.approval ? 'Request' : 'Join',
        ButtonVariant.filled,
        () => _run(() => actions.join(c.id)),
      ),
    };
    return AppButton(
      label: label,
      variant: variant,
      compact: true,
      loading: _busy,
      onPressed: onTap,
    );
  }
}
