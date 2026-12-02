import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/features/profile/profile_providers.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

enum FriendAction { send, cancel, accept, decline, unfriend, block, unblock }

/// Runs a friend/block action, updates the open profile (if any) and
/// re-reads the account so every list reflects the new relationship.
/// Errors are shown as a toast; returns null on failure.
///
/// Uses the provider container (not a WidgetRef) so it is safe to finish
/// after the calling widget is gone.
Future<UserProfile?> performFriendAction(
  BuildContext context,
  String userId,
  FriendAction action,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = container.read(usersRepositoryProvider);
  try {
    final profile = await switch (action) {
      FriendAction.send => repo.sendFriendRequest(userId),
      FriendAction.cancel => repo.cancelFriendRequest(userId),
      FriendAction.accept => repo.acceptFriendRequest(userId),
      FriendAction.decline => repo.declineFriendRequest(userId),
      FriendAction.unfriend => repo.unfriend(userId),
      FriendAction.block => repo.block(userId),
      FriendAction.unblock => repo.unblock(userId),
    };
    if (container.exists(profileProvider(userId))) {
      container.read(profileProvider(userId).notifier).set(profile);
    }
    await container.read(sessionProvider.notifier).refreshMe();
    return profile;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return null;
  }
}

/// Asks before blocking, then blocks.
Future<UserProfile?> confirmBlock(BuildContext context, UserSummary user) async {
  final ok = await confirm(
    context,
    title: 'Block ${user.displayName}?',
    message:
        "They won't be able to find your profile, see your posts or message "
        'you. Any friendship or pending request is removed.',
    confirmLabel: 'Block',
    destructive: true,
  );
  if (!ok || !context.mounted) return null;
  return performFriendAction(context, user.id, FriendAction.block);
}

Future<UserProfile?> confirmUnblock(
  BuildContext context,
  UserSummary user,
) async {
  final ok = await confirm(
    context,
    title: 'Unblock ${user.displayName}?',
    message: 'They will be able to see your profile and send you requests.',
    confirmLabel: 'Unblock',
  );
  if (!ok || !context.mounted) return null;
  return performFriendAction(context, user.id, FriendAction.unblock);
}

Future<UserProfile?> confirmUnfriend(
  BuildContext context,
  UserSummary user,
) async {
  final ok = await confirm(
    context,
    title: 'Remove ${user.displayName} from friends?',
    confirmLabel: 'Unfriend',
    destructive: true,
  );
  if (!ok || !context.mounted) return null;
  return performFriendAction(context, user.id, FriendAction.unfriend);
}

/// A compact relationship-aware button for user rows (search, friend lists).
/// The relationship comes from the signed-in account, so it stays in sync
/// with actions taken anywhere in the app.
class FriendButton extends ConsumerStatefulWidget {
  final UserSummary user;

  const FriendButton({super.key, required this.user});

  @override
  ConsumerState<FriendButton> createState() => _FriendButtonState();
}

class _FriendButtonState extends ConsumerState<FriendButton> {
  bool _busy = false;

  Future<void> _run(FriendAction action) async {
    setState(() => _busy = true);
    await performFriendAction(context, widget.user.id, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final relationship = relationshipFor(me, widget.user.id);

    Widget button(
      String label,
      VoidCallback? onPressed, {
      ButtonVariant variant = ButtonVariant.filled,
    }) => AppButton(
      label: label,
      compact: true,
      loading: _busy,
      variant: variant,
      onPressed: onPressed,
    );

    return switch (relationship) {
      Relationship.self => const SizedBox.shrink(),
      Relationship.none => button('Add', () => _run(FriendAction.send)),
      Relationship.outgoingRequest => button(
        'Requested',
        () => _run(FriendAction.cancel),
        variant: ButtonVariant.outlined,
      ),
      Relationship.incomingRequest => button(
        'Accept',
        () => _run(FriendAction.accept),
      ),
      Relationship.friends => button(
        'Friends',
        null,
        variant: ButtonVariant.outlined,
      ),
      Relationship.blocked => button('Unblock', () async {
        setState(() => _busy = true);
        await confirmUnblock(context, widget.user);
        if (mounted) setState(() => _busy = false);
      }, variant: ButtonVariant.outlined),
    };
  }
}
