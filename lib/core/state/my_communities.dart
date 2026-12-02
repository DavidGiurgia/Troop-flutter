import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/repositories/communities_repository.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';

/// Communities the current user is a member of, in their chosen order.
/// Used by the home tabs, the composer's audience picker and the
/// communities screen.
class MyCommunities extends AsyncNotifier<List<Community>> {
  @override
  Future<List<Community>> build() async {
    if (ref.watch(sessionUserIdProvider) == null) return const [];
    return ref.read(communitiesRepositoryProvider).mine();
  }

  Future<void> refresh() async {
    try {
      state = AsyncData(await ref.read(communitiesRepositoryProvider).mine());
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError(e, st);
    }
  }

  /// Adds or replaces a community after join/create/edit; drops it when the
  /// user is no longer a member.
  void upsert(Community community) {
    final current = state.valueOrNull;
    if (current == null) return;
    final index = current.indexWhere((c) => c.id == community.id);
    if (!community.myRole.isMember) {
      if (index >= 0) remove(community.id);
      return;
    }
    final next = [...current];
    if (index >= 0) {
      next[index] = community;
    } else {
      next.add(community);
    }
    state = AsyncData(next);
  }

  void remove(String id) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.where((c) => c.id != id).toList());
  }

  /// Reorders locally at once, then saves the order.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final next = [...current];
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, moved);
    state = AsyncData(next);
    await ref
        .read(usersRepositoryProvider)
        .setCommunityOrder(next.map((c) => c.id).toList());
  }
}

final myCommunitiesProvider =
    AsyncNotifierProvider<MyCommunities, List<Community>>(MyCommunities.new);
