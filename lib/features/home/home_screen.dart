import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/repositories/posts_repository.dart';
import 'package:zic_flutter/core/state/my_communities.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/features/communities/community_screen.dart';
import 'package:zic_flutter/features/notifications/notifications_providers.dart';
import 'package:zic_flutter/features/notifications/notifications_screen.dart';
import 'package:zic_flutter/features/posts/composer_screen.dart';
import 'package:zic_flutter/features/posts/widgets/post_list.dart';
import 'package:zic_flutter/features/search/search_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Feed tabs: everything, friends only, then one tab per community.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communities =
        ref.watch(myCommunitiesProvider).valueOrNull ?? const <Community>[];
    final unread = ref.watch(notificationsUnreadCountProvider);

    return DefaultTabController(
      // A new key when the community list changes resets the controller.
      key: ValueKey(communities.map((c) => c.id).join(',')),
      length: 2 + communities.length,
      child: Scaffold(
        appBar: AppBar(
          title: const TroopLogo(height: 24),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => push(context, const SearchScreen()),
            ),
            IconButton(
              icon: CountBadge(
                count: unread,
                child: const Icon(Icons.notifications_none),
              ),
              onPressed: () => push(context, const NotificationsScreen()),
            ),
            const SizedBox(width: 4),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              const Tab(text: 'For you'),
              const Tab(text: 'Friends'),
              for (final c in communities) Tab(text: c.name),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            const _Feed(scope: FeedScope.all),
            const _Feed(scope: FeedScope.friends),
            for (final c in communities) _CommunityFeed(community: c),
          ],
        ),
      ),
    );
  }
}

class _Feed extends StatelessWidget {
  final FeedScope scope;

  const _Feed({required this.scope});

  @override
  Widget build(BuildContext context) {
    final provider = feedProvider(scope);
    return PostList(
      value: provider,
      notifier: provider.notifier,
      empty: EmptyView(
        icon: scope == FeedScope.all
            ? Icons.dynamic_feed_outlined
            : Icons.people_outline,
        title: 'Nothing here yet',
        message: scope == FeedScope.all
            ? 'Add friends or join communities to fill your feed.'
            : 'Posts from your friends show up here.',
        action: AppButton(
          label: 'Write the first post',
          compact: true,
          variant: ButtonVariant.outlined,
          onPressed: () => pushModal(context, const ComposerScreen()),
        ),
      ),
    );
  }
}

class _CommunityFeed extends StatelessWidget {
  final Community community;

  const _CommunityFeed({required this.community});

  @override
  Widget build(BuildContext context) {
    final provider = communityPostsProvider(community.id);
    return PostList(
      value: provider,
      notifier: provider.notifier,
      showCommunity: false,
      header: ListTile(
        dense: true,
        title: Text(
          community.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${community.memberCount} members'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            push(context, CommunityScreen(communityId: community.id)),
      ),
      empty: EmptyView(
        icon: Icons.forum_outlined,
        title: 'No posts yet',
        action: community.canPost
            ? AppButton(
                label: 'Start the conversation',
                compact: true,
                variant: ButtonVariant.outlined,
                onPressed: () => pushModal(
                  context,
                  ComposerScreen(communityId: community.id),
                ),
              )
            : null,
      ),
    );
  }
}
