import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/state/paged.dart';
import 'package:zic_flutter/features/posts/widgets/post_card.dart';
import 'package:zic_flutter/shared/widgets/paged_list.dart';

/// Any paginated post list (feed, profile, community).
///
/// Usage: `PostList(value: feedProvider(scope), notifier: feedProvider(scope).notifier, ...)`
class PostList extends ConsumerWidget {
  final ProviderListenable<AsyncValue<Paged<String>>> value;
  final ProviderListenable<PagedNotifier<String, dynamic>> notifier;
  final Widget empty;
  final Widget? header;
  final bool showCommunity;
  final bool showReplyingTo;
  final ScrollController? controller;

  const PostList({
    super.key,
    required this.value,
    required this.notifier,
    required this.empty,
    this.header,
    this.showCommunity = true,
    this.showReplyingTo = true,
    this.controller,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PagedListView<String>(
      value: ref.watch(value),
      controller: controller,
      header: header,
      empty: empty,
      onRefresh: () => ref.read(notifier).refresh(),
      onLoadMore: () => ref.read(notifier).loadMore(),
      separated: false,
      itemBuilder: (context, id, _) => PostCard(
        key: ValueKey(id),
        postId: id,
        divider: true,
        showCommunity: showCommunity,
        showReplyingTo: showReplyingTo,
      ),
    );
  }
}
