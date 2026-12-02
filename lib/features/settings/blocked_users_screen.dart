import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/features/friends/friend_actions.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

final blockedUsersProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) {
  ref.watch(sessionUserIdProvider);
  return ref.read(usersRepositoryProvider).blocked();
});

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: AsyncBody<List<UserProfile>>(
        value: ref.watch(blockedUsersProvider),
        onRetry: () => ref.invalidate(blockedUsersProvider),
        builder: (users) {
          // Unblocked users drop out as soon as the account refreshes.
          final list = users
              .where((u) => me?.blockedIds.contains(u.id) ?? true)
              .toList();
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.block,
              title: 'No blocked users',
              message: "People you block can't see your profile or posts.",
            );
          }
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, i) => UserTile(
              key: ValueKey(list[i].id),
              user: list[i],
              trailing: FriendButton(user: list[i]),
            ),
          );
        },
      ),
    );
  }
}
