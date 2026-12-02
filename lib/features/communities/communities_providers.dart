import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/communities_repository.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/my_communities.dart';
import 'package:zic_flutter/core/state/paged.dart';
import 'package:zic_flutter/core/state/post_store.dart';

/// Latest known version of communities changed by an action in this session
/// (join, leave, edit...), so every list shows the same state. A `null`
/// value means the community was deleted.
class CommunityPatches extends Notifier<Map<String, Community?>> {
  @override
  Map<String, Community?> build() {
    ref.watch(sessionUserIdProvider);
    return const {};
  }

  void put(Community community) => state = {...state, community.id: community};

  void deleted(String id) => state = {...state, id: null};
}

final communityPatchesProvider =
    NotifierProvider<CommunityPatches, Map<String, Community?>>(
      CommunityPatches.new,
    );

/// One community's details, as shown on its screen.
class CommunityNotifier
    extends AutoDisposeFamilyAsyncNotifier<Community, String> {
  @override
  Future<Community> build(String arg) async {
    final community = await ref.read(communitiesRepositoryProvider).get(arg);
    // Keep lists in sync with the fresh copy (safe: we're past the
    // synchronous part of build).
    _syncLists(ref, community);
    return community;
  }

  void set(Community community) => state = AsyncData(community);

  Future<void> reload() async {
    final community = await ref.read(communitiesRepositoryProvider).get(arg);
    applyCommunity(ref, community);
  }
}

final communityProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityNotifier, Community, String>(CommunityNotifier.new);

void _syncLists(Ref ref, Community community) {
  ref.read(communityPatchesProvider.notifier).put(community);
  ref.read(myCommunitiesProvider.notifier).upsert(community);
}

/// Spreads a fresh copy of [community] everywhere it is shown.
void applyCommunity(Ref ref, Community community) {
  _syncLists(ref, community);
  if (ref.exists(communityProvider(community.id))) {
    ref.read(communityProvider(community.id).notifier).set(community);
  }
}

/// Discover list, keyed by the search query ('' = everything).
class DiscoverNotifier extends PagedNotifier<Community, String> {
  @override
  Future<PageResult<Community>> fetchPage(String arg, String? cursor) => ref
      .read(communitiesRepositoryProvider)
      .discover(query: arg, cursor: cursor);
}

final discoverCommunitiesProvider = AsyncNotifierProvider.autoDispose
    .family<DiscoverNotifier, Paged<Community>, String>(DiscoverNotifier.new);

/// Members of a community (with their roles).
class CommunityMembersNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<CommunityMember>, String> {
  @override
  Future<List<CommunityMember>> build(String arg) =>
      ref.read(communitiesRepositoryProvider).members(arg);

  void set(List<CommunityMember> members) => state = AsyncData(members);
}

final communityMembersProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityMembersNotifier, List<CommunityMember>, String>(
      CommunityMembersNotifier.new,
    );

/// Pending join requests (admins only).
class CommunityRequestsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<UserSummary>, String> {
  @override
  Future<List<UserSummary>> build(String arg) =>
      ref.read(communitiesRepositoryProvider).requests(arg);

  void set(List<UserSummary> users) => state = AsyncData(users);
}

final communityRequestsProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityRequestsNotifier, List<UserSummary>, String>(
      CommunityRequestsNotifier.new,
    );

/// The current user's friends (for the invite picker).
final myFriendsProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) async {
  final meId = ref.watch(sessionUserIdProvider);
  if (meId == null) return const [];
  return ref.read(usersRepositoryProvider).friendsOf(meId);
});

/// Membership and management actions shared by the screens.
class CommunityActions {
  final Ref _ref;

  CommunityActions(this._ref);

  CommunitiesRepository get _repo => _ref.read(communitiesRepositoryProvider);

  void _refreshPosts(String id) {
    if (_ref.exists(communityPostsProvider(id))) {
      _ref.invalidate(communityPostsProvider(id));
    }
  }

  /// Join, request to join, or accept an invitation.
  Future<Community> join(String id) async {
    final community = await _repo.join(id);
    applyCommunity(_ref, community);
    _refreshPosts(id);
    return community;
  }

  /// Leave, cancel a request, or decline an invitation.
  Future<Community> leave(String id) async {
    final community = await _repo.leave(id);
    applyCommunity(_ref, community);
    _ref.read(myCommunitiesProvider.notifier).remove(id);
    _refreshPosts(id);
    return community;
  }

  Future<Community> create(CommunityInput input) async {
    final community = await _repo.create(input);
    applyCommunity(_ref, community);
    return community;
  }

  Future<Community> update(String id, CommunityInput input) async {
    final community = await _repo.update(id, input);
    applyCommunity(_ref, community);
    return community;
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    _ref.read(myCommunitiesProvider.notifier).remove(id);
    _ref.read(communityPatchesProvider.notifier).deleted(id);
  }

  /// Re-fetches the community (member / request counts changed).
  Future<void> reload(String id) async {
    try {
      applyCommunity(_ref, await _repo.get(id));
    } catch (_) {
      // Counts are cosmetic; the next open refreshes them.
    }
  }

  Future<void> removeMember(String id, String userId) async {
    final members = await _repo.removeMember(id, userId);
    _setMembers(id, members);
    await reload(id);
  }

  Future<void> setAdmin(String id, String userId, bool admin) async {
    _setMembers(id, await _repo.setAdmin(id, userId, admin));
  }

  void _setMembers(String id, List<CommunityMember> members) {
    if (_ref.exists(communityMembersProvider(id))) {
      _ref.read(communityMembersProvider(id).notifier).set(members);
    }
  }

  Future<void> acceptRequest(String id, String userId) async {
    _setRequests(id, await _repo.acceptRequest(id, userId));
    if (_ref.exists(communityMembersProvider(id))) {
      _ref.invalidate(communityMembersProvider(id));
    }
    await reload(id);
  }

  Future<void> declineRequest(String id, String userId) async {
    _setRequests(id, await _repo.declineRequest(id, userId));
    await reload(id);
  }

  void _setRequests(String id, List<UserSummary> users) {
    if (_ref.exists(communityRequestsProvider(id))) {
      _ref.read(communityRequestsProvider(id).notifier).set(users);
    }
  }

  /// Returns the invitee's resulting status.
  Future<String> invite(String id, String userId) => _repo.invite(id, userId);
}

final communityActionsProvider = Provider(CommunityActions.new);
