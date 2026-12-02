import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/state/my_communities.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/communities/community_editor_screen.dart';
import 'package:zic_flutter/features/communities/widgets/community_widgets.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/paged_list.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Bottom tab: the user's communities, then discover / search.
class CommunitiesTab extends ConsumerStatefulWidget {
  const CommunitiesTab({super.key});

  @override
  ConsumerState<CommunitiesTab> createState() => _CommunitiesTabState();
}

class _CommunitiesTabState extends ConsumerState<CommunitiesTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _editingOrder = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted && value.trim() != _query) {
        setState(() => _query = value.trim());
      }
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() => _query = '');
  }

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(myCommunitiesProvider.notifier).refresh(),
      ref.read(discoverCommunitiesProvider(_query).notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myCommunitiesProvider);
    final count = mine.valueOrNull?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editingOrder ? 'Edit order' : 'Communities'),
        actions: [
          if (_editingOrder)
            TextButton(
              onPressed: () => setState(() => _editingOrder = false),
              child: const Text('Done'),
            )
          else
            IconButton(
              tooltip: 'Create community',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () =>
                  pushModal(context, const CommunityEditorScreen()),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _editingOrder
          ? _ReorderList(communities: mine.valueOrNull ?? const [])
          : _buildBrowse(context, mine, count),
    );
  }

  Widget _buildBrowse(
    BuildContext context,
    AsyncValue<List<Community>> mine,
    int count,
  ) {
    final discover = discoverCommunitiesProvider(_query);
    final patches = ref.watch(communityPatchesProvider);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_query.isEmpty) ...[
          SectionLabel(
            'Yours',
            trailing: count > 1
                ? TextButton(
                    onPressed: () => setState(() => _editingOrder = true),
                    child: Text(
                      'Edit order',
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  )
                : null,
          ),
          _MineSection(value: mine),
        ],
        const SectionLabel('Discover'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: ValueListenableBuilder(
            valueListenable: _search,
            builder: (context, value, _) => TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                _debounce?.cancel();
                setState(() => _query = v.trim());
              },
              decoration: InputDecoration(
                hintText: 'Search communities',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
        ),
      ],
    );

    return PagedListView<Community>(
      value: ref.watch(discover),
      header: header,
      separated: false,
      onRefresh: _refresh,
      onLoadMore: () => ref.read(discover.notifier).loadMore(),
      empty: EmptyView(
        icon: Icons.travel_explore_outlined,
        title: _query.isEmpty ? 'No communities yet' : 'No matches',
        message: _query.isEmpty
            ? 'Be the first to start one.'
            : 'Try a different name.',
        action: _query.isEmpty
            ? AppButton(
                label: 'Create a community',
                compact: true,
                variant: ButtonVariant.outlined,
                onPressed: () =>
                    pushModal(context, const CommunityEditorScreen()),
              )
            : null,
      ),
      itemBuilder: (context, c, _) {
        if (patches.containsKey(c.id) && patches[c.id] == null) {
          return const SizedBox.shrink();
        }
        return CommunityTile(key: ValueKey(c.id), community: c);
      },
    );
  }
}

class _MineSection extends ConsumerWidget {
  final AsyncValue<List<Community>> value;

  const _MineSection({required this.value});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = value.valueOrNull;
    if (items == null) {
      if (value.hasError) {
        return ErrorView(
          error: value.error,
          onRetry: () => ref.read(myCommunitiesProvider.notifier).refresh(),
        );
      }
      return const LoadingView();
    }
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Text(
          'You haven\'t joined any communities yet. Find one below or create '
          'your own.',
          style: TextStyle(color: context.muted, fontSize: 14),
        ),
      );
    }
    return Column(
      children: [
        for (final c in items)
          CommunityTile(
            key: ValueKey(c.id),
            community: c,
            showMembership: false,
            trailing: const Icon(Icons.chevron_right),
          ),
      ],
    );
  }
}

class _ReorderList extends ConsumerWidget {
  final List<Community> communities;

  const _ReorderList({required this.communities});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.symmetric(vertical: 8),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          'Drag to choose the order of your community tabs on Home.',
          style: TextStyle(color: context.muted, fontSize: 13),
        ),
      ),
      itemCount: communities.length,
      onReorder: (oldIndex, newIndex) => runGuarded(
        context,
        () => ref
            .read(myCommunitiesProvider.notifier)
            .reorder(oldIndex, newIndex),
      ),
      itemBuilder: (context, i) {
        final c = communities[i];
        return ReorderableDragStartListener(
          key: ValueKey(c.id),
          index: i,
          child: ListTile(
            leading: CommunityThumb(community: c, size: 40),
            title: Text(
              c.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: Icon(Icons.drag_handle, color: context.muted),
          ),
        );
      },
    );
  }
}
