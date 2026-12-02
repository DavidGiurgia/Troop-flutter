import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/notification.dart';
import 'package:zic_flutter/core/models/page.dart';
import 'package:zic_flutter/core/realtime/socket_service.dart';
import 'package:zic_flutter/core/repositories/notifications_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/paged.dart';

/// Live count of unread notifications: fetched once, then pushed by the
/// socket (and re-fetched after every reconnect). The notifications screen
/// adjusts it locally for instant feedback.
///
/// Also refreshes the account when a friend notification arrives, so pending
/// request counts and relationship buttons stay current.
class UnreadNotificationsCount extends Notifier<int> {
  @override
  int build() {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return 0;
    final socket = ref.watch(socketServiceProvider);

    final subs = <StreamSubscription<dynamic>>[
      socket.notificationsUnread.listen((count) => state = count),
      socket.connection.listen((connected) {
        if (connected) _fetch();
      }),
      socket.notifications.listen((n) {
        if (n.type == NotificationType.friendRequest ||
            n.type == NotificationType.friendAccepted) {
          ref.read(sessionProvider.notifier).refreshMe();
        }
      }),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });

    _fetch();
    return 0;
  }

  Future<void> _fetch() async {
    try {
      state = await ref.read(notificationsRepositoryProvider).unreadCount();
    } catch (_) {
      // Keep the last known count; the socket will correct it.
    }
  }

  void decrement() {
    if (state > 0) state = state - 1;
  }

  void clear() => state = 0;
}

final notificationsUnreadCountProvider =
    NotifierProvider<UnreadNotificationsCount, int>(
      UnreadNotificationsCount.new,
    );

/// The notification list, keyed by the signed-in user's id. New
/// notifications arrive through the socket while it is open.
class NotificationsNotifier extends PagedNotifier<AppNotification, String> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  UnreadNotificationsCount get _unread =>
      ref.read(notificationsUnreadCountProvider.notifier);

  @override
  Future<PageResult<AppNotification>> fetchPage(String arg, String? cursor) =>
      _repo.list(cursor: cursor);

  @override
  Future<Paged<AppNotification>> build(String arg) {
    final socket = ref.watch(socketServiceProvider);
    final subs = <StreamSubscription<dynamic>>[
      socket.notifications.listen((n) {
        final items = state.valueOrNull?.items;
        if (items == null || items.any((i) => i.id == n.id)) return;
        prepend(n);
      }),
      socket.connection.listen((connected) {
        if (connected && state.hasValue) refresh().catchError((_) {});
      }),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return super.build(arg);
  }

  AppNotification? _find(String id) {
    for (final n in state.valueOrNull?.items ?? const <AppNotification>[]) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Marks one as read (optimistically; failures are harmless).
  Future<void> markRead(String id) async {
    final n = _find(id);
    if (n == null || n.read) return;
    updateItems((items) => [for (final i in items) i.id == id ? i.markRead() : i]);
    _unread.decrement();
    try {
      await _repo.markRead(id);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    final before = state.valueOrNull?.items;
    updateItems((items) => [for (final i in items) i.read ? i : i.markRead()]);
    _unread.clear();
    try {
      await _repo.markAllRead();
    } catch (e) {
      if (before != null) updateItems((_) => before);
      rethrow;
    }
  }

  /// Removes one; restores it if the server refuses.
  Future<void> delete(String id) async {
    final items = state.valueOrNull?.items;
    if (items == null) return;
    final index = items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    final removed = items[index];
    removeWhere((i) => i.id == id);
    if (!removed.read) _unread.decrement();
    try {
      await _repo.delete(id);
    } catch (e) {
      updateItems((list) {
        final next = [...list];
        next.insert(index.clamp(0, next.length), removed);
        return next;
      });
      rethrow;
    }
  }
}

final notificationsProvider = AsyncNotifierProvider.autoDispose
    .family<NotificationsNotifier, Paged<AppNotification>, String>(
      NotificationsNotifier.new,
    );
