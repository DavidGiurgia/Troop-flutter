import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Picks one friend. Returns null when cancelled.
Future<UserSummary?> pickFriend(
  BuildContext context, {
  String title = 'New message',
  Set<String> excludeIds = const {},
}) async {
  final picked = await pushModal<List<UserSummary>>(
    context,
    FriendsPickerScreen(title: title, excludeIds: excludeIds),
  );
  return picked == null || picked.isEmpty ? null : picked.first;
}

/// Picks any number of friends. Returns null when cancelled.
Future<List<UserSummary>?> pickFriends(
  BuildContext context, {
  String title = 'Add people',
  Set<String> excludeIds = const {},
  List<UserSummary> selected = const [],
  String doneLabel = 'Done',
}) => pushModal<List<UserSummary>>(
  context,
  FriendsPickerScreen(
    title: title,
    multi: true,
    excludeIds: excludeIds,
    initialSelection: selected,
    doneLabel: doneLabel,
  ),
);

/// Friends list with a search filter, single or multi select. Pops with the
/// chosen users.
class FriendsPickerScreen extends ConsumerStatefulWidget {
  final String title;
  final bool multi;
  final Set<String> excludeIds;
  final List<UserSummary> initialSelection;
  final String doneLabel;

  const FriendsPickerScreen({
    super.key,
    required this.title,
    this.multi = false,
    this.excludeIds = const {},
    this.initialSelection = const [],
    this.doneLabel = 'Done',
  });

  @override
  ConsumerState<FriendsPickerScreen> createState() =>
      _FriendsPickerScreenState();
}

class _FriendsPickerScreenState extends ConsumerState<FriendsPickerScreen> {
  final _search = TextEditingController();
  late final _selected = <String, UserSummary>{
    for (final u in widget.initialSelection) u.id: u,
  };
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(UserSummary u) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return u.fullname.toLowerCase().contains(q) ||
        u.username.toLowerCase().contains(q);
  }

  void _tap(UserSummary user) {
    if (!widget.multi) {
      Navigator.pop(context, [user]);
      return;
    }
    setState(() {
      if (_selected.remove(user.id) == null) _selected[user.id] = user;
    });
  }

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(chatFriendsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.multi)
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, _selected.values.toList()),
              child: Text(
                _selected.isEmpty
                    ? widget.doneLabel
                    : '${widget.doneLabel} (${_selected.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.foreground,
                ),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search friends',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: context.subtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: AsyncBody(
              value: friends,
              onRetry: () => ref.invalidate(chatFriendsProvider),
              builder: (all) {
                final candidates = all
                    .where((u) => !widget.excludeIds.contains(u.id))
                    .toList();
                if (candidates.isEmpty) {
                  return EmptyView(
                    icon: Icons.group_outlined,
                    title: all.isEmpty ? 'No friends yet' : 'Everyone is here',
                    message: all.isEmpty
                        ? 'You can chat with people once you are friends.'
                        : 'All your friends are already in this chat.',
                  );
                }
                final visible = candidates.where(_matches).toList();
                if (visible.isEmpty) {
                  return const EmptyView(
                    icon: Icons.search_off,
                    title: 'No matches',
                  );
                }
                return ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final user = visible[i];
                    final selected = _selected.containsKey(user.id);
                    return UserTile(
                      user: user,
                      onTap: () => _tap(user),
                      trailing: widget.multi
                          ? Icon(
                              selected
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              color: selected
                                  ? AppColors.accent
                                  : context.muted,
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
