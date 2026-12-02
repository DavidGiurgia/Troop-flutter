import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/network/api_client.dart';

class CommunityInput {
  final String? name;
  final String? description;
  final JoinPolicy? joinPolicy;
  final bool? onlyAdminsCanPost;
  final bool? allowAnonymousPosts;
  final List<String>? rules;
  final MediaItem? banner;
  final bool removeBanner;

  const CommunityInput({
    this.name,
    this.description,
    this.joinPolicy,
    this.onlyAdminsCanPost,
    this.allowAnonymousPosts,
    this.rules,
    this.banner,
    this.removeBanner = false,
  });

  Json toJson() => {
    if (name != null) 'name': name,
    if (description != null) 'description': description,
    if (joinPolicy != null) 'joinPolicy': joinPolicy!.name,
    if (onlyAdminsCanPost != null) 'onlyAdminsCanPost': onlyAdminsCanPost,
    if (allowAnonymousPosts != null) 'allowAnonymousPosts': allowAnonymousPosts,
    if (rules != null) 'rules': rules,
    if (banner != null) 'banner': banner!.toJson()
    else if (removeBanner) 'banner': null,
  };
}

class CommunitiesRepository {
  final ApiClient _api;

  CommunitiesRepository(this._api);

  Future<Community> _one(Future<dynamic> call) async =>
      Community.fromJson(Json.from(await call as Map));

  Future<PageResult<Community>> discover({String? query, String? cursor}) async =>
      PageResult.fromJson(
        await _api.get<Json>(
          '/communities',
          query: {'q': query?.trim().isEmpty == true ? null : query, 'cursor': cursor},
        ),
        Community.fromJson,
      );

  Future<List<Community>> mine() async =>
      parseList(await _api.get('/communities/mine'), Community.fromJson);

  Future<Community> get(String id) => _one(_api.get('/communities/$id'));

  Future<Community> create(CommunityInput input) =>
      _one(_api.post('/communities', data: input.toJson()));

  Future<Community> update(String id, CommunityInput input) =>
      _one(_api.patch('/communities/$id', data: input.toJson()));

  Future<void> delete(String id) => _api.delete('/communities/$id');

  Future<Community> join(String id) => _one(_api.post('/communities/$id/join'));

  /// Leave, cancel a pending request, or decline an invitation.
  Future<Community> leave(String id) =>
      _one(_api.post('/communities/$id/leave'));

  Future<List<CommunityMember>> members(String id) async => parseList(
    await _api.get('/communities/$id/members'),
    CommunityMember.fromJson,
  );

  Future<List<CommunityMember>> removeMember(String id, String userId) async =>
      parseList(
        await _api.delete('/communities/$id/members/$userId'),
        CommunityMember.fromJson,
      );

  Future<List<CommunityMember>> setAdmin(
    String id,
    String userId,
    bool admin,
  ) async => parseList(
    admin
        ? await _api.post('/communities/$id/admins/$userId')
        : await _api.delete('/communities/$id/admins/$userId'),
    CommunityMember.fromJson,
  );

  Future<List<UserSummary>> requests(String id) async => parseList(
    await _api.get('/communities/$id/requests'),
    UserSummary.fromJson,
  );

  Future<List<UserSummary>> acceptRequest(String id, String userId) async =>
      parseList(
        await _api.post('/communities/$id/requests/$userId/accept'),
        UserSummary.fromJson,
      );

  Future<List<UserSummary>> declineRequest(String id, String userId) async =>
      parseList(
        await _api.post('/communities/$id/requests/$userId/decline'),
        UserSummary.fromJson,
      );

  /// Returns the invitee's resulting status (invited, member, ...).
  Future<String> invite(String id, String userId) async {
    final res = await _api.post<Json>('/communities/$id/invitations/$userId');
    return res['status'] as String? ?? 'invited';
  }
}

final communitiesRepositoryProvider = Provider(
  (ref) => CommunitiesRepository(ref.watch(apiClientProvider)),
);
