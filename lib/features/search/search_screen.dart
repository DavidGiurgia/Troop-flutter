import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/friends/friend_actions.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/* ── Providers ── */

final userSearchProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, String>((ref, query) {
      ref.watch(sessionUserIdProvider);
      return ref.read(usersRepositoryProvider).search(query);
    });

final suggestionsProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) {
  ref.watch(sessionUserIdProvider);
  return ref.read(usersRepositoryProvider).suggestions();
});

class RecentSearches extends AutoDisposeAsyncNotifier<List<UserProfile>> {
  @override
  Future<List<UserProfile>> build() {
    ref.watch(sessionUserIdProvider);
    return ref.read(usersRepositoryProvider).recentSearches();
  }

  UsersRepository get _repo => ref.read(usersRepositoryProvider);

  /// Moves [user] to the top (best effort).
  void add(UserProfile user) {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData([user, ...current.where((u) => u.id != user.id)]);
    }
    _repo.addRecentSearch(user.id).catchError((_) {});
  }

  Future<void> remove(String id) async {
    final before = state.valueOrNull;
    if (before == null) return;
    state = AsyncData(before.where((u) => u.id != id).toList());
    try {
      await _repo.removeRecentSearch(id);
    } catch (e) {
      state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> clear() async {
    final before = state.valueOrNull;
    state = const AsyncData([]);
    try {
      await _repo.clearRecentSearches();
    } catch (e) {
      if (before != null) state = AsyncData(before);
      rethrow;
    }
  }
}

final recentSearchesProvider =
    AsyncNotifierProvider.autoDispose<RecentSearches, List<UserProfile>>(
      RecentSearches.new,
    );

/* ── Screen ── */

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    final query = text.trim();
    if (query.isEmpty) {
      setState(() => _query = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = query);
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
  }

  void _open(UserProfile user) {
    FocusScope.of(context).unfocus();
    ref.read(recentSearchesProvider.notifier).add(user);
    push(context, ProfileScreen(userId: user.id));
  }

  @override
  Widget build(BuildContext context) {
    // Keep recents alive while showing results, so opening one updates them.
    ref.listen(recentSearchesProvider, (_, _) {});
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            inputFormatters: [LengthLimitingTextInputFormatter(50)],
            onChanged: _onChanged,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Search people',
              isDense: true,
              filled: true,
              fillColor: context.subtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              prefixIcon: Icon(Icons.search, color: context.muted, size: 20),
              suffixIcon: ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: _clear,
                      ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: _query.isEmpty
            ? _Discover(onOpen: _open)
            : _Results(query: _query, onOpen: _open),
      ),
    );
  }
}

String _subtitle(UserProfile user) => user.mutualFriendCount > 0
    ? '@${user.username} · ${plural(user.mutualFriendCount, 'mutual friend')}'
    : '@${user.username}';

class _Results extends ConsumerWidget {
  final String query;
  final void Function(UserProfile user) onOpen;

  const _Results({required this.query, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(userSearchProvider(query));
    return AsyncBody<List<UserProfile>>(
      value: value,
      onRetry: () => ref.invalidate(userSearchProvider(query)),
      builder: (users) {
        if (users.isEmpty) {
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              EmptyView(
                icon: Icons.person_search_outlined,
                title: 'No one found',
                message: 'No results for "$query".',
              ),
            ],
          );
        }
        return ListView.builder(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: users.length,
          itemBuilder: (context, i) {
            final user = users[i];
            return UserTile(
              key: ValueKey(user.id),
              user: user,
              subtitle: _subtitle(user),
              trailing: FriendButton(user: user),
              onTap: () => onOpen(user),
            );
          },
        );
      },
    );
  }
}

class _Discover extends ConsumerWidget {
  final void Function(UserProfile user) onOpen;

  const _Discover({required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentSearchesProvider).valueOrNull ?? const [];
    final suggestions = ref.watch(suggestionsProvider);
    final me = ref.watch(meProvider);

    // Suggestions the user already acted on drop out of the list.
    final suggested = (suggestions.valueOrNull ?? const <UserProfile>[])
        .where(
          (u) =>
              me == null ||
              (!me.friendIds.contains(u.id) && !me.blockedIds.contains(u.id)),
        )
        .toList();

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (recent.isNotEmpty) ...[
          SectionLabel(
            'Recent',
            trailing: TextButton(
              onPressed: () => runGuarded(
                context,
                () => ref.read(recentSearchesProvider.notifier).clear(),
              ),
              child: Text(
                'Clear all',
                style: TextStyle(color: context.foreground, fontSize: 13),
              ),
            ),
          ),
          for (final user in recent)
            UserTile(
              key: ValueKey('recent-${user.id}'),
              user: user,
              onTap: () => onOpen(user),
              trailing: IconButton(
                tooltip: 'Remove',
                icon: Icon(Icons.close, size: 18, color: context.muted),
                onPressed: () => runGuarded(
                  context,
                  () =>
                      ref.read(recentSearchesProvider.notifier).remove(user.id),
                ),
              ),
            ),
        ],
        if (suggestions.hasError && suggested.isEmpty)
          ErrorView(
            error: suggestions.error,
            onRetry: () => ref.invalidate(suggestionsProvider),
          )
        else if (suggestions.isLoading && !suggestions.hasValue)
          const LoadingView()
        else if (suggested.isNotEmpty) ...[
          const SectionLabel('Suggested'),
          for (final user in suggested)
            UserTile(
              key: ValueKey('suggested-${user.id}'),
              user: user,
              subtitle: _subtitle(user),
              trailing: FriendButton(user: user),
              onTap: () => onOpen(user),
            ),
        ] else if (recent.isEmpty)
          const EmptyView(
            icon: Icons.person_search_outlined,
            title: 'Find your people',
            message: 'Search by name or username.',
          ),
      ],
    );
  }
}
