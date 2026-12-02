import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:zic_flutter/core/config.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/notification.dart';
import 'package:zic_flutter/core/network/api_client.dart';
import 'package:zic_flutter/core/session/session.dart';

class TypingEvent {
  final String roomId;
  final String userId;
  final bool isTyping;

  const TypingEvent(this.roomId, this.userId, this.isTyping);
}

/// The app's single authenticated socket. Exposes server events as streams;
/// listeners cancel their subscriptions when they go away.
class SocketService {
  final ApiClient _api;
  io.Socket? _socket;

  final _messageNew = StreamController<Message>.broadcast();
  final _messageUpdated = StreamController<Message>.broadcast();
  final _roomUpdated = StreamController<Room>.broadcast();
  final _roomRemoved = StreamController<String>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _notification = StreamController<AppNotification>.broadcast();
  final _notificationsUnread = StreamController<int>.broadcast();
  final _connected = StreamController<bool>.broadcast();

  SocketService(this._api);

  Stream<Message> get messageNew => _messageNew.stream;
  Stream<Message> get messageUpdated => _messageUpdated.stream;
  Stream<Room> get roomUpdated => _roomUpdated.stream;
  Stream<String> get roomRemoved => _roomRemoved.stream;
  Stream<TypingEvent> get typing => _typing.stream;
  Stream<AppNotification> get notifications => _notification.stream;
  Stream<int> get notificationsUnread => _notificationsUnread.stream;

  /// Emits true on (re)connect: listeners can resync what they missed.
  Stream<bool> get connection => _connected.stream;

  bool get isConnected => _socket?.connected ?? false;

  void connect() {
    if (_socket != null) return;
    final socket = io.io(AppConfig.baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
      'reconnection': true,
      'reconnectionDelay': 1000,
      'reconnectionDelayMax': 10000,
      // Evaluated on every (re)connect, so a refreshed token is picked up.
      'auth': (void Function(Map) send) =>
          send({'token': _api.tokens.accessToken ?? ''}),
    });

    socket.onConnect((_) => _connected.add(true));
    socket.onDisconnect((_) => _connected.add(false));
    socket.on('auth_error', (_) async {
      // The access token expired: refresh it and let the socket reconnect.
      if (await _api.refreshSession()) socket.connect();
    });

    void on(String event, void Function(Json data) handle) {
      socket.on(event, (data) {
        if (data is! Map) return;
        try {
          handle(Json.from(data));
        } catch (e) {
          debugPrint('Bad "$event" payload: $e');
        }
      });
    }

    on('message:new', (d) => _messageNew.add(Message.fromJson(d)));
    on('message:updated', (d) => _messageUpdated.add(Message.fromJson(d)));
    on('room:updated', (d) => _roomUpdated.add(Room.fromJson(d)));
    on('room:removed', (d) => _roomRemoved.add(d['roomId'] as String));
    on(
      'typing',
      (d) => _typing.add(
        TypingEvent(
          d['roomId'] as String,
          d['userId'] as String,
          d['isTyping'] == true,
        ),
      ),
    );
    on(
      'notification:new',
      (d) => _notification.add(AppNotification.fromJson(d)),
    );
    on('notifications:unread', (d) => _notificationsUnread.add(parseInt(d['count'])));

    _socket = socket..connect();
  }

  void sendTyping(String roomId, bool isTyping) {
    _socket?.emit('typing', {'roomId': roomId, 'isTyping': isTyping});
  }

  void markRoomRead(String roomId) {
    _socket?.emit('room:read', {'roomId': roomId});
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
    for (final c in [
      _messageNew,
      _messageUpdated,
      _roomUpdated,
      _roomRemoved,
      _typing,
      _notification,
      _notificationsUnread,
      _connected,
    ]) {
      c.close();
    }
  }
}

/// Connected while a user is signed in; torn down on logout.
final socketServiceProvider = Provider<SocketService>((ref) {
  final userId = ref.watch(sessionUserIdProvider);
  final service = SocketService(ref.watch(apiClientProvider));
  if (userId != null) service.connect();
  ref.onDispose(service.dispose);
  return service;
});
