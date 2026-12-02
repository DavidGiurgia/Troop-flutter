import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/realtime/socket_service.dart';
import 'package:zic_flutter/core/repositories/chat_repository.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/paged.dart';

/// Which chat rooms are on screen right now (a stack: chats can be opened
/// from inside other chats). Plain mutable state, nothing rebuilds on it.
class OpenRooms {
  final _ids = <String>[];

  void opened(String roomId) => _ids.add(roomId);

  void closed(String roomId) => _ids.remove(roomId);

  /// The chat the user is looking at.
  String? get current => _ids.isEmpty ? null : _ids.last;

  bool isOpen(String roomId) => current == roomId;
}

final openRoomsProvider = Provider<OpenRooms>((ref) {
  ref.watch(sessionUserIdProvider);
  return OpenRooms();
});

/// A copy of [room] whose last message is [message].
Room _withLastMessage(Room room, Message message, {required int unreadCount}) =>
    Room(
      id: room.id,
      type: room.type,
      topic: room.topic,
      creatorId: room.creatorId,
      participants: room.participants,
      joinCode: room.joinCode,
      allowJoinCode: room.allowJoinCode,
      expiresAt: room.expiresAt,
      lastMessage: LastMessage(
        id: message.id,
        senderId: message.sender?.id,
        senderName: message.sender?.displayName ?? '',
        content: message.content,
        createdAt: message.createdAt,
      ),
      lastActivityAt: message.createdAt.isAfter(room.lastActivityAt)
          ? message.createdAt
          : room.lastActivityAt,
      unreadCount: unreadCount,
      createdAt: room.createdAt,
    );

/// The signed-in user's chats, most recently active first, kept live by the
/// socket.
class ChatRoomsNotifier extends AsyncNotifier<List<Room>> {
  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  @override
  Future<List<Room>> build() async {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return const [];
    final socket = ref.watch(socketServiceProvider);

    final subs = <StreamSubscription<dynamic>>[
      socket.roomUpdated.listen(upsert),
      socket.roomRemoved.listen(remove),
      socket.messageNew.listen(_onMessage),
      socket.connection.listen((connected) {
        if (connected && state.hasValue) refresh().ignore();
      }),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });

    return _sorted(await _repo.rooms());
  }

  OpenRooms get _open => ref.read(openRoomsProvider);

  List<Room> _sorted(List<Room> rooms) {
    final open = _open;
    return [
      for (final r in rooms)
        if (open.isOpen(r.id) && r.unreadCount > 0)
          r.copyWith(unreadCount: 0)
        else
          r,
    ]..sort((a, b) => b.lastActivityAt.compareTo(a.lastActivityAt));
  }

  Future<void> refresh() async {
    try {
      state = AsyncData(_sorted(await _repo.rooms()));
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError(e, st);
    }
  }

  Room? byId(String roomId) {
    for (final r in state.valueOrNull ?? const <Room>[]) {
      if (r.id == roomId) return r;
    }
    return null;
  }

  /// Adds or replaces a room.
  void upsert(Room room) {
    final rooms = state.valueOrNull;
    if (rooms == null) return;
    state = AsyncData(_sorted([room, ...rooms.where((r) => r.id != room.id)]));
  }

  void remove(String roomId) {
    final rooms = state.valueOrNull;
    if (rooms == null) return;
    state = AsyncData(rooms.where((r) => r.id != roomId).toList());
  }

  void markRead(String roomId) {
    final room = byId(roomId);
    if (room != null && room.unreadCount > 0) {
      upsert(room.copyWith(unreadCount: 0));
    }
    final socket = ref.read(socketServiceProvider);
    if (socket.isConnected) {
      socket.markRoomRead(roomId);
    } else {
      _repo.markRead(roomId).then(upsert, onError: (_) {});
    }
  }

  void _onMessage(Message message) {
    final room = byId(message.roomId);
    if (room == null) {
      // A chat we don't know yet (e.g. a first private message).
      refresh().ignore();
      return;
    }
    final mine = message.sender?.id == ref.read(sessionUserIdProvider);
    final open = _open.isOpen(room.id);
    upsert(
      _withLastMessage(
        room,
        message,
        unreadCount: mine || open ? room.unreadCount : room.unreadCount + 1,
      ),
    );
    if (open && !mine) markRead(room.id);
  }
}

final chatRoomsProvider = AsyncNotifierProvider<ChatRoomsNotifier, List<Room>>(
  ChatRoomsNotifier.new,
);

/// One room from the list, or null when it isn't (yet) in it.
final chatRoomProvider = Provider.family<Room?, String>((ref, roomId) {
  final rooms = ref.watch(chatRoomsProvider).valueOrNull;
  if (rooms == null) return null;
  for (final r in rooms) {
    if (r.id == roomId) return r;
  }
  return null;
});

/// Total unread messages across chats.
final chatUnreadCountProvider = Provider<int>((ref) {
  final rooms = ref.watch(chatRoomsProvider).valueOrNull ?? const <Room>[];
  return rooms
      .where((r) => !r.isExpired)
      .fold(0, (sum, r) => sum + r.unreadCount);
});

/// The signed-in user's friends (for pickers).
final chatFriendsProvider = FutureProvider.autoDispose<List<UserProfile>>((
  ref,
) async {
  final userId = ref.watch(sessionUserIdProvider);
  if (userId == null) return const [];
  final friends = await ref.read(usersRepositoryProvider).friendsOf(userId);
  return friends..sort(
    (a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
  );
});

/* ───────────── Messages ───────────── */

/// A room's messages, newest first. Handles optimistic sends and live
/// updates for that room.
class ChatMessagesNotifier extends PagedNotifier<Message, String> {
  int _localSeq = 0;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  @override
  Future<PageResult<Message>> fetchPage(String arg, String? cursor) =>
      _repo.messages(arg, cursor: cursor);

  @override
  Future<Paged<Message>> build(String arg) {
    ref.watch(sessionUserIdProvider);
    final socket = ref.watch(socketServiceProvider);
    final subs = <StreamSubscription<dynamic>>[
      socket.messageNew.listen((m) {
        if (m.roomId == arg) _onNew(m);
      }),
      socket.messageUpdated.listen((m) {
        if (m.roomId == arg) _replace(m);
      }),
      socket.connection.listen((connected) {
        if (connected) _resync();
      }),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return super.build(arg);
  }

  List<Message> get _items => state.valueOrNull?.items ?? const [];

  bool _has(String id) => _items.any((m) => m.id == id);

  void _onNew(Message message) {
    if (_has(message.id)) {
      _replace(message);
      return;
    }
    // My own message coming back over the socket before the HTTP response:
    // take the place of its optimistic copy.
    final meId = ref.read(sessionUserIdProvider);
    if (message.sender?.id == meId) {
      final pending = _items.lastWhereOrNull(
        (m) =>
            m.status == SendStatus.sending &&
            m.content == message.content &&
            m.replyTo?.id == message.replyTo?.id,
      );
      if (pending != null) {
        updateItems(
          (items) => [for (final m in items) m.id == pending.id ? message : m],
        );
        return;
      }
    }
    updateItems((items) => _insertSorted(items, message));
  }

  /// Inserts below any pending messages, keeping newest-first order.
  List<Message> _insertSorted(List<Message> items, Message message) {
    final result = [...items];
    var i = 0;
    while (i < result.length &&
        (result[i].isPending ||
            result[i].createdAt.isAfter(message.createdAt))) {
      i++;
    }
    result.insert(i, message);
    return result;
  }

  void _replace(Message message) => updateItems(
    (items) => [for (final m in items) m.id == message.id ? message : m],
  );

  /// After a reconnect: pull the latest page and merge it in.
  Future<void> _resync() async {
    final current = state.valueOrNull;
    if (current == null) return;
    try {
      final page = await fetchPage(arg, null);
      final latest = state.valueOrNull ?? current;
      final pending = latest.items.where((m) => m.isPending).toList();
      final sent = latest.items.where((m) => !m.isPending).toList();
      final fresh = {for (final m in page.items) m.id: m};
      final overlaps = sent.any((m) => fresh.containsKey(m.id));
      if (!overlaps) {
        // Missed too much: start over from the latest page.
        state = AsyncData(
          Paged(
            items: [...pending, ...page.items],
            nextCursor: page.nextCursor,
          ),
        );
        return;
      }
      final known = sent.map((m) => m.id).toSet();
      final merged = [
        ...page.items.where((m) => !known.contains(m.id)),
        for (final m in sent) fresh[m.id] ?? m,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = AsyncData(latest.copyWith(items: [...pending, ...merged]));
    } catch (_) {
      // Keep what we have.
    }
  }

  /// Sends optimistically: shows the message at once, then swaps in the
  /// server's copy (or marks it failed).
  Future<void> send(String content, {Message? replyTo}) async {
    final me = ref.read(meProvider);
    final text = content.trim();
    if (me == null || text.isEmpty) return;
    final local = Message(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}-${_localSeq++}',
      roomId: arg,
      sender: UserSummary(
        id: me.id,
        username: me.username,
        fullname: me.fullname,
        avatarUrl: me.avatarUrl,
      ),
      content: text,
      replyTo: replyTo == null
          ? null
          : ReplyPreview(
              id: replyTo.id,
              content: replyTo.content,
              senderName: replyTo.sender?.displayName ?? '',
              deleted: replyTo.deleted,
            ),
      createdAt: DateTime.now(),
      status: SendStatus.sending,
    );
    prepend(local);
    await _deliver(local);
  }

  Future<void> retry(String localId) async {
    final local = _items.firstWhereOrNull((m) => m.id == localId);
    if (local == null || local.status != SendStatus.failed) return;
    final sending = local.copyWith(status: SendStatus.sending);
    // Move it back to the bottom.
    updateItems((items) => [sending, ...items.where((m) => m.id != localId)]);
    await _deliver(sending);
  }

  void discard(String localId) => removeWhere((m) => m.id == localId);

  Future<void> _deliver(Message local) async {
    try {
      final sent = await _repo.send(
        arg,
        local.content,
        replyTo: local.replyTo?.id,
      );
      if (!_has(local.id)) {
        // The socket copy already replaced it.
        return;
      }
      if (_has(sent.id)) {
        removeWhere((m) => m.id == local.id);
      } else {
        updateItems(
          (items) => [for (final m in items) m.id == local.id ? sent : m],
        );
      }
    } catch (_) {
      updateItems(
        (items) => [
          for (final m in items)
            m.id == local.id ? m.copyWith(status: SendStatus.failed) : m,
        ],
      );
    }
  }

  Future<void> edit(String messageId, String content) async {
    _replace(await _repo.edit(messageId, content.trim()));
  }

  Future<void> unsend(String messageId) async {
    _replace(await _repo.unsend(messageId));
  }
}

final chatMessagesProvider = AsyncNotifierProvider.autoDispose
    .family<ChatMessagesNotifier, Paged<Message>, String>(
      ChatMessagesNotifier.new,
    );

extension _FirstWhereOrNull<T> on List<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final e in this) {
      if (test(e)) return e;
    }
    return null;
  }

  T? lastWhereOrNull(bool Function(T) test) {
    for (final e in reversed) {
      if (test(e)) return e;
    }
    return null;
  }
}
