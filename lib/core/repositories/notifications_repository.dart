import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/notification.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/network/api_client.dart';

class NotificationsRepository {
  final ApiClient _api;

  NotificationsRepository(this._api);

  Future<PageResult<AppNotification>> list({String? cursor}) async =>
      PageResult.fromJson(
        await _api.get<Json>('/notifications', query: {'cursor': cursor}),
        AppNotification.fromJson,
      );

  Future<int> unreadCount() async =>
      parseInt((await _api.get<Json>('/notifications/unread-count'))['count']);

  Future<void> markRead(String id) => _api.patch('/notifications/$id/read');

  Future<void> markAllRead() => _api.patch('/notifications/read-all');

  Future<void> delete(String id) => _api.delete('/notifications/$id');
}

final notificationsRepositoryProvider = Provider(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);
