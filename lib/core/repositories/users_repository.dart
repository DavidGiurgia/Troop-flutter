import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/network/api_client.dart';

class UsersRepository {
  final ApiClient _api;

  UsersRepository(this._api);

  Future<Me> me() async => Me.fromJson(await _api.get<Json>('/users/me'));

  /// Pass [avatar] to set a new avatar; [removeAvatar] to clear it.
  Future<Me> updateMe({
    String? fullname,
    String? username,
    String? bio,
    MediaItem? avatar,
    bool removeAvatar = false,
  }) async {
    final data = <String, dynamic>{
      if (fullname != null) 'fullname': fullname,
      if (username != null) 'username': username,
      if (bio != null) 'bio': bio,
      if (avatar != null) 'avatar': avatar.toJson()
      else if (removeAvatar) 'avatar': null,
    };
    return Me.fromJson(await _api.patch<Json>('/users/me', data: data));
  }

  Future<void> deleteAccount() => _api.delete('/users/me');

  Future<UserProfile> profile(String id) async =>
      UserProfile.fromJson(await _api.get<Json>('/users/$id'));

  Future<List<UserProfile>> friendsOf(String id) async =>
      parseList(await _api.get('/users/$id/friends'), UserProfile.fromJson);

  Future<List<UserProfile>> search(String query) async => parseList(
    await _api.get('/users/search', query: {'q': query}),
    UserProfile.fromJson,
  );

  Future<List<UserProfile>> suggestions() async =>
      parseList(await _api.get('/users/suggestions'), UserProfile.fromJson);

  Future<List<UserProfile>> recentSearches() async => parseList(
    await _api.get('/users/me/recent-searches'),
    UserProfile.fromJson,
  );

  Future<void> addRecentSearch(String userId) =>
      _api.post('/users/me/recent-searches/$userId');

  Future<void> removeRecentSearch(String userId) =>
      _api.delete('/users/me/recent-searches/$userId');

  Future<void> clearRecentSearches() =>
      _api.delete('/users/me/recent-searches');

  Future<void> setCommunityOrder(List<String> ids) =>
      _api.put('/users/me/community-order', data: {'ids': ids});

  /* ── Friends & blocks: each returns the other user's updated profile ── */

  Future<UserProfile> _profileCall(Future<dynamic> call) async =>
      UserProfile.fromJson(Json.from(await call as Map));

  Future<UserProfile> sendFriendRequest(String id) =>
      _profileCall(_api.post('/friends/requests/$id'));

  Future<UserProfile> cancelFriendRequest(String id) =>
      _profileCall(_api.delete('/friends/requests/$id'));

  Future<UserProfile> acceptFriendRequest(String id) =>
      _profileCall(_api.post('/friends/requests/$id/accept'));

  Future<UserProfile> declineFriendRequest(String id) =>
      _profileCall(_api.post('/friends/requests/$id/decline'));

  Future<UserProfile> unfriend(String id) =>
      _profileCall(_api.delete('/friends/$id'));

  Future<UserProfile> block(String id) =>
      _profileCall(_api.post('/blocks/$id'));

  Future<UserProfile> unblock(String id) =>
      _profileCall(_api.delete('/blocks/$id'));

  Future<List<UserProfile>> blocked() async =>
      parseList(await _api.get('/blocks'), UserProfile.fromJson);

  Future<List<UserProfile>> incomingRequests() async =>
      parseList(await _api.get('/friends/requests'), UserProfile.fromJson);

  Future<List<UserProfile>> outgoingRequests() async =>
      parseList(await _api.get('/friends/requests/sent'), UserProfile.fromJson);
}

final usersRepositoryProvider = Provider(
  (ref) => UsersRepository(ref.watch(apiClientProvider)),
);
