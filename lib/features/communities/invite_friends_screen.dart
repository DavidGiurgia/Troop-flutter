import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// Picks friends (who aren't members yet) and invites them.
class InviteFriendsScreen extends ConsumerStatefulWidget {
  final String communityId;

  const InviteFriendsScreen({super.key, required this.communityId});

  @override
  ConsumerState<InviteFriendsScreen> createState() =>
      _InviteFriendsScreenState();
}

class _InviteFriendsScreenState extends ConsumerState<InviteFriendsScreen> {
  final _search = TextEditingController();
  final Set<String> _selected = {};
  String _filter = '';
  bool _sending = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_selected.isEmpty) return;
    setState(() => _sending = true);
    final actions = ref.read(communityActionsProvider);
    var invited = 0, added = 0, already = 0, failed = 0;
    Object? lastError;
    for (final userId in List.of(_selected)) {
      try {
        final status = await actions.invite(widget.communityId, userId);
        switch (status) {
          case 'invited':
            invited++;
          case 'member':
            added++;
          default:
            already++;
        }
      } catch (e) {
        failed++;
        lastError = e;
      }
    }
    if (!mounted) return;
    if (added > 0) {
      ref.invalidate(communityMembersProvider(widget.communityId));
      actions.reload(widget.communityId);
    }
    final parts = [
      if (invited > 0) '${plural(invited, 'invite')} sent',
      if (added > 0) '${plural(added, 'request')} approved',
      if (already > 0) '$already already invited',
      if (failed > 0) '$failed failed',
    ];
    if (failed > 0 && invited + added + already == 0) {
      showError(context, lastError!);
      setState(() => _sending = false);
      return;
    }
    showToast(context, parts.join(' · '));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(myFriendsProvider);
    final members = ref.watch(communityMembersProvider(widget.communityId));
    final memberIds = {for (final m in members.valueOrNull ?? const []) m.id};

    // Wait for both lists so members never flash as invitable.
    final AsyncValue<List<UserProfile>> value = members.hasError
        ? AsyncError(members.error!, members.stackTrace ?? StackTrace.empty)
        : !members.hasValue
        ? const AsyncLoading()
        : friends;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invite friends'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: AppButton(
                label: _selected.isEmpty
                    ? 'Invite'
                    : 'Invite (${_selected.length})',
                compact: true,
                loading: _sending,
                onPressed: _selected.isEmpty ? null : _send,
              ),
            ),
          ),
        ],
      ),
      body: AsyncBody<List<UserProfile>>(
        value: value,
        onRetry: () {
          ref.invalidate(myFriendsProvider);
          ref.invalidate(communityMembersProvider(widget.communityId));
        },
        builder: (all) {
          final candidates = all
              .where((f) => !memberIds.contains(f.id))
              .toList();
          if (candidates.isEmpty) {
            return EmptyView(
              icon: Icons.people_outline,
              title: all.isEmpty
                  ? 'No friends yet'
                  : 'All your friends are here',
              message: all.isEmpty
                  ? 'Add friends to invite them to communities.'
                  : 'Every friend of yours is already a member.',
            );
          }
          final q = _filter.toLowerCase();
          final shown = q.isEmpty
              ? candidates
              : candidates
                    .where(
                      (f) =>
                          f.username.toLowerCase().contains(q) ||
                          f.fullname.toLowerCase().contains(q),
                    )
                    .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _filter = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search friends',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _filter.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() => _filter = '');
                            },
                          ),
                  ),
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? EmptyView(
                        icon: Icons.search_off,
                        title: 'No friends match "$_filter"',
                      )
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (context, i) {
                          final f = shown[i];
                          final selected = _selected.contains(f.id);
                          return UserTile(
                            key: ValueKey(f.id),
                            user: f,
                            onTap: _sending
                                ? null
                                : () => setState(
                                    () => selected
                                        ? _selected.remove(f.id)
                                        : _selected.add(f.id),
                                  ),
                            trailing: Icon(
                              selected
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              color: selected
                                  ? AppColors.accent
                                  : context.hairline,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
