import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/network/api_client.dart';

class ChatRepository {
  final ApiClient _api;

  ChatRepository(this._api);

  Future<Room> _room(Future<dynamic> call) async =>
      Room.fromJson(Json.from(await call as Map));

  Future<List<Room>> rooms() async =>
      parseList(await _api.get('/rooms'), Room.fromJson);

  Future<Room> room(String id) => _room(_api.get('/rooms/$id'));

  Future<Room> openPrivate(String userId) =>
      _room(_api.post('/rooms/private', data: {'userId': userId}));

  Future<Room> createGroup(String topic, List<String> participantIds) => _room(
    _api.post(
      '/rooms/group',
      data: {'topic': topic, 'participantIds': participantIds},
    ),
  );

  Future<Room> createTemporary({
    required String topic,
    required int durationMinutes,
    bool allowJoinCode = true,
    List<String> participantIds = const [],
  }) => _room(
    _api.post(
      '/rooms/temporary',
      data: {
        'topic': topic,
        'durationMinutes': durationMinutes,
        'allowJoinCode': allowJoinCode,
        'participantIds': participantIds,
      },
    ),
  );

  Future<Room> update(String id, {String? topic, bool? allowJoinCode}) => _room(
    _api.patch(
      '/rooms/$id',
      data: {
        if (topic != null) 'topic': topic,
        if (allowJoinCode != null) 'allowJoinCode': allowJoinCode,
      },
    ),
  );

  Future<void> delete(String id) => _api.delete('/rooms/$id');

  Future<void> leave(String id) => _api.post('/rooms/$id/leave');

  Future<Room> addParticipants(String id, List<String> userIds) => _room(
    _api.post('/rooms/$id/participants', data: {'userIds': userIds}),
  );

  Future<Room> removeParticipant(String id, String userId) =>
      _room(_api.delete('/rooms/$id/participants/$userId'));

  Future<RoomPreview> previewByCode(String code) async => RoomPreview.fromJson(
    await _api.get<Json>('/rooms/code/${Uri.encodeComponent(code.trim())}'),
  );

  Future<Room> joinByCode(String code) =>
      _room(_api.post('/rooms/join', data: {'code': code.trim()}));

  Future<Room> markRead(String id) => _room(_api.post('/rooms/$id/read'));

  /// Newest first.
  Future<PageResult<Message>> messages(String roomId, {String? cursor}) async =>
      PageResult.fromJson(
        await _api.get<Json>('/rooms/$roomId/messages', query: {'cursor': cursor}),
        Message.fromJson,
      );

  Future<Message> send(String roomId, String content, {String? replyTo}) async =>
      Message.fromJson(
        await _api.post<Json>(
          '/rooms/$roomId/messages',
          data: {'content': content, if (replyTo != null) 'replyTo': replyTo},
        ),
      );

  Future<Message> edit(String messageId, String content) async =>
      Message.fromJson(
        await _api.patch<Json>('/messages/$messageId', data: {'content': content}),
      );

  Future<Message> unsend(String messageId) async =>
      Message.fromJson(await _api.delete<Json>('/messages/$messageId'));
}

final chatRepositoryProvider = Provider(
  (ref) => ChatRepository(ref.watch(apiClientProvider)),
);
