import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';

/// Another user's profile. Friend and block actions replace it with the
/// profile the API returns.
class ProfileNotifier extends AutoDisposeFamilyAsyncNotifier<UserProfile, String> {
  @override
  Future<UserProfile> build(String arg) {
    ref.watch(sessionUserIdProvider); // reset on logout / account switch
    return ref.read(usersRepositoryProvider).profile(arg);
  }

  void set(UserProfile profile) => state = AsyncData(profile);

  Future<void> reload() async {
    try {
      state = AsyncData(await ref.read(usersRepositoryProvider).profile(arg));
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError(e, st);
      rethrow;
    }
  }
}

final profileProvider = AsyncNotifierProvider.autoDispose
    .family<ProfileNotifier, UserProfile, String>(ProfileNotifier.new);

/// The signed-in user as a [UserProfile], for rendering the own profile with
/// the same widgets as anyone else's.
UserProfile profileFromMe(Me me) => UserProfile(
  id: me.id,
  username: me.username,
  fullname: me.fullname,
  avatarUrl: me.avatarUrl,
  bio: me.bio,
  friendCount: me.friendCount,
  mutualFriendCount: 0,
  relationship: Relationship.self,
  createdAt: me.createdAt,
);

/// The live relationship with [userId], derived from the signed-in account
/// (which is refreshed after every friend action).
Relationship relationshipFor(Me me, String userId) {
  if (userId == me.id) return Relationship.self;
  if (me.blockedIds.contains(userId)) return Relationship.blocked;
  if (me.friendIds.contains(userId)) return Relationship.friends;
  if (me.outgoingRequestIds.contains(userId)) {
    return Relationship.outgoingRequest;
  }
  if (me.incomingRequestIds.contains(userId)) {
    return Relationship.incomingRequest;
  }
  return Relationship.none;
}
