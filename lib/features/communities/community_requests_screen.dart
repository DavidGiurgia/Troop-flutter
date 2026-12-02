import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Pending join requests, for admins.
class CommunityRequestsScreen extends ConsumerWidget {
  final String communityId;

  const CommunityRequestsScreen({super.key, required this.communityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = communityRequestsProvider(communityId);
    final requests = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(title: const Text('Join requests')),
      body: AsyncBody<List<UserSummary>>(
        value: requests,
        onRetry: () => ref.invalidate(provider),
        builder: (users) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(provider);
            await ref.read(provider.future);
          },
          child: users.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    EmptyView(
                      icon: Icons.how_to_reg_outlined,
                      title: 'No pending requests',
                      message: 'New requests to join show up here.',
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: users.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, i) => _RequestTile(
                    key: ValueKey(users[i].id),
                    communityId: communityId,
                    user: users[i],
                  ),
                ),
        ),
      ),
    );
  }
}

class _RequestTile extends ConsumerStatefulWidget {
  final String communityId;
  final UserSummary user;

  const _RequestTile({
    super.key,
    required this.communityId,
    required this.user,
  });

  @override
  ConsumerState<_RequestTile> createState() => _RequestTileState();
}

class _RequestTileState extends ConsumerState<_RequestTile> {
  bool? _accepting; // null = idle

  Future<void> _respond(bool accept) async {
    setState(() => _accepting = accept);
    final actions = ref.read(communityActionsProvider);
    final u = widget.user;
    final ok = await runGuarded(
      context,
      () => accept
          ? actions.acceptRequest(widget.communityId, u.id)
          : actions.declineRequest(widget.communityId, u.id),
    );
    if (!mounted) return;
    setState(() => _accepting = null);
    if (ok) {
      showToast(
        context,
        accept ? '${u.displayName} joined' : 'Request declined',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _accepting != null;
    return UserTile(
      user: widget.user,
      onTap: () => push(context, ProfileScreen(userId: widget.user.id)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            label: 'Decline',
            compact: true,
            variant: ButtonVariant.text,
            loading: _accepting == false,
            onPressed: busy ? null : () => _respond(false),
          ),
          const SizedBox(width: 4),
          AppButton(
            label: 'Accept',
            compact: true,
            loading: _accepting == true,
            onPressed: busy ? null : () => _respond(true),
          ),
        ],
      ),
    );
  }
}
