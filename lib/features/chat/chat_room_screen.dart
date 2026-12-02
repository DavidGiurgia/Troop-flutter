import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/realtime/socket_service.dart';
import 'package:zic_flutter/core/repositories/chat_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/paged.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/room_details_screen.dart';
import 'package:zic_flutter/features/chat/widgets/message_bubble.dart';
import 'package:zic_flutter/features/chat/widgets/room_avatar.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

const _typingIdle = Duration(seconds: 3);
const _typingStale = Duration(seconds: 6);

/// A single conversation.
class ChatRoomScreen extends ConsumerStatefulWidget {
  final String roomId;

  /// Shown until the live copy from the rooms list is available.
  final Room? initial;

  const ChatRoomScreen({super.key, required this.roomId, this.initial});

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  late final OpenRooms _openRooms;
  late final SocketService _socket;
  final _subs = <StreamSubscription<dynamic>>[];

  Room? _fetched;
  Message? _replyTo;
  Message? _editing;
  bool _closed = false;

  bool _typingSent = false;
  Timer? _typingTimer;

  /// Who else is typing, each with a timer that clears a stale flag.
  final _typers = <String, Timer>{};

  Timer? _expiryTimer;

  String get _roomId => widget.roomId;

  @override
  void initState() {
    super.initState();
    _openRooms = ref.read(openRoomsProvider)..opened(_roomId);
    _socket = ref.read(socketServiceProvider);
    _subs.addAll([
      _socket.typing.listen(_onTyping),
      _socket.roomRemoved.listen((id) {
        if (id == _roomId) _close('This chat is no longer available');
      }),
    ]);
    _input.addListener(_onInputChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(chatRoomsProvider.notifier).markRead(_roomId);
      if (ref.read(chatRoomProvider(_roomId)) == null) _fetchRoom();
    });
  }

  @override
  void dispose() {
    _openRooms.closed(_roomId);
    for (final s in _subs) {
      s.cancel();
    }
    _typingTimer?.cancel();
    _expiryTimer?.cancel();
    for (final t in _typers.values) {
      t.cancel();
    }
    if (_typingSent) _socket.sendTyping(_roomId, false);
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _fetchRoom() async {
    try {
      final room = await ref.read(chatRepositoryProvider).room(_roomId);
      if (!mounted) return;
      setState(() => _fetched = room);
      ref.read(chatRoomsProvider.notifier).upsert(room);
    } on ApiException catch (e) {
      if (e.isNotFound || e.isForbidden) {
        _close('This chat is no longer available');
      }
    } catch (_) {
      // Messages show their own error and retry.
    }
  }

  /// Leaves the screen (and anything pushed above it).
  void _close([String? message]) {
    if (_closed || !mounted) return;
    _closed = true;
    ref.read(chatRoomsProvider.notifier).remove(_roomId);
    if (message != null) showToast(context, message);
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    navigator.popUntil((r) => r == route);
    navigator.pop();
  }

  /* ───────────── Typing ───────────── */

  void _onInputChanged() {
    if (_input.text.trim().isEmpty) {
      _stopTyping();
      return;
    }
    if (!_typingSent) {
      _typingSent = true;
      _socket.sendTyping(_roomId, true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(_typingIdle, _stopTyping);
  }

  void _stopTyping() {
    _typingTimer?.cancel();
    if (!_typingSent) return;
    _typingSent = false;
    _socket.sendTyping(_roomId, false);
  }

  void _onTyping(TypingEvent e) {
    if (e.roomId != _roomId || e.userId == ref.read(sessionUserIdProvider)) {
      return;
    }
    setState(() {
      _typers.remove(e.userId)?.cancel();
      if (e.isTyping) {
        _typers[e.userId] = Timer(_typingStale, () {
          if (mounted) setState(() => _typers.remove(e.userId));
        });
      }
    });
  }

  String? _typingText(Room? room) {
    if (_typers.isEmpty) return null;
    final names = [
      for (final id in _typers.keys)
        room?.participants
                .where((p) => p.id == id)
                .map((p) => p.displayName.split(' ').first)
                .firstOrNull ??
            'Someone',
    ];
    if (room?.isPrivate ?? false) return 'typing…';
    return switch (names.length) {
      1 => '${names[0]} is typing…',
      2 => '${names[0]} and ${names[1]} are typing…',
      _ => 'Several people are typing…',
    };
  }

  /* ───────────── Actions ───────────── */

  ChatMessagesNotifier get _messages =>
      ref.read(chatMessagesProvider(_roomId).notifier);

  Future<void> _submit() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _stopTyping();
    final editing = _editing;
    if (editing != null) {
      if (text == editing.content) {
        _cancelCompose();
        return;
      }
      final ok = await runGuarded(
        context,
        () => _messages.edit(editing.id, text),
      );
      if (ok && mounted) _cancelCompose();
      return;
    }
    final reply = _replyTo;
    _input.clear();
    setState(() => _replyTo = null);
    await _messages.send(text, replyTo: reply);
  }

  void _cancelCompose() {
    final wasEditing = _editing != null;
    setState(() {
      _replyTo = null;
      _editing = null;
    });
    if (wasEditing) _input.clear();
  }

  void _reply(Message m) {
    setState(() {
      _editing = null;
      _replyTo = m;
    });
    _focus.requestFocus();
  }

  void _edit(Message m) {
    setState(() {
      _replyTo = null;
      _editing = m;
    });
    _input
      ..text = m.content
      ..selection = TextSelection.collapsed(offset: m.content.length);
    _focus.requestFocus();
  }

  Future<void> _unsend(Message m) async {
    final ok = await confirm(
      context,
      title: 'Unsend message?',
      message: 'It will be removed for everyone in this chat.',
      confirmLabel: 'Unsend',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await runGuarded(context, () => _messages.unsend(m.id));
  }

  void _showMessageActions(
    Message m, {
    required bool mine,
    required bool canWrite,
  }) {
    if (m.status == SendStatus.failed) {
      showActions(context, [
        SheetAction(
          icon: Icons.refresh,
          label: 'Retry',
          onTap: () => _messages.retry(m.id),
        ),
        SheetAction(
          icon: Icons.delete_outline,
          label: 'Delete',
          destructive: true,
          onTap: () => _messages.discard(m.id),
        ),
      ]);
      return;
    }
    if (m.deleted || m.isPending) return;
    showActions(context, [
      if (canWrite)
        SheetAction(icon: Icons.reply, label: 'Reply', onTap: () => _reply(m)),
      SheetAction(
        icon: Icons.copy,
        label: 'Copy',
        onTap: () {
          Clipboard.setData(ClipboardData(text: m.content));
          showToast(context, 'Copied');
        },
      ),
      if (mine && canWrite) ...[
        SheetAction(
          icon: Icons.edit_outlined,
          label: 'Edit',
          onTap: () => _edit(m),
        ),
        SheetAction(
          icon: Icons.undo,
          label: 'Unsend',
          destructive: true,
          onTap: () => _unsend(m),
        ),
      ],
    ]);
  }

  Future<void> _openDetails(Room room) async {
    final closed = await push<bool>(
      context,
      RoomDetailsScreen(roomId: room.id, initial: room),
    );
    if (closed == true && mounted) _close();
  }

  void _scheduleExpiry(Room? room) {
    _expiryTimer?.cancel();
    final expires = room?.expiresAt;
    if (expires == null) return;
    final left = expires.difference(DateTime.now());
    if (left.isNegative) return;
    _expiryTimer = Timer(left + const Duration(seconds: 1), () {
      if (mounted) setState(() {});
    });
  }

  /* ───────────── Build ───────────── */

  @override
  Widget build(BuildContext context) {
    final meId = ref.watch(sessionUserIdProvider) ?? '';
    final room =
        ref.watch(chatRoomProvider(_roomId)) ?? _fetched ?? widget.initial;
    final messages = ref.watch(chatMessagesProvider(_roomId));

    ref.listen(chatMessagesProvider(_roomId), (_, next) {
      final error = next.error;
      if (error is ApiException && (error.isNotFound || error.isForbidden)) {
        _close('This chat is no longer available');
      }
    });
    ref.listen(chatRoomProvider(_roomId), (prev, next) {
      if (next?.expiresAt != prev?.expiresAt) _scheduleExpiry(next);
    });
    if (_expiryTimer == null) _scheduleExpiry(room);

    final expired = room?.isExpired ?? false;
    final typing = _typingText(room);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: room == null
            ? const SizedBox.shrink()
            : InkWell(
                onTap: () => _openDetails(room),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      RoomAvatar(room: room, meId: meId, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              room.title(meId),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              typing ?? _subtitle(room, meId),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: typing != null
                                    ? AppColors.accent
                                    : context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        actions: [
          if (room != null)
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () => _openDetails(room),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: AsyncBody(
              value: messages,
              onRetry: () => ref.invalidate(chatMessagesProvider(_roomId)),
              builder: (data) =>
                  _messageList(data, room, meId, canWrite: !expired),
            ),
          ),
          if (expired)
            _EndedBar()
          else
            _Composer(
              controller: _input,
              focusNode: _focus,
              replyTo: _replyTo,
              editing: _editing,
              onCancel: _cancelCompose,
              onSend: _submit,
            ),
        ],
      ),
    );
  }

  String _subtitle(Room room, String meId) {
    if (room.isPrivate) {
      final other = room.otherParticipant(meId);
      return other == null ? '' : '@${other.username}';
    }
    final people = plural(room.participants.length, 'member');
    if (room.expiresAt case final expires? when room.isTemporary) {
      return '$people · ${room.isExpired ? 'ended' : 'ends ${timeLeft(expires)}'}';
    }
    return people;
  }

  Widget _messageList(
    Paged<Message> data,
    Room? room,
    String meId, {
    required bool canWrite,
  }) {
    final items = data.items;
    if (items.isEmpty) {
      return EmptyView(
        icon: Icons.waving_hand_outlined,
        title: 'Say hi',
        message: room == null || room.isPrivate
            ? 'This is the start of your conversation.'
            : 'This is the start of ${room.title(meId)}.',
      );
    }
    final group = room != null && !room.isPrivate;

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // Reversed: "after" is the top, where older messages are.
        if (n.metrics.extentAfter < 600) _messages.loadMore();
        return false;
      },
      child: ListView.builder(
        reverse: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == items.length) return _top(data);
          final m = items[i];
          final older = i + 1 < items.length ? items[i + 1] : null;
          final newDay =
              older == null || !_sameDay(older.createdAt, m.createdAt);
          final firstOfRun = newDay || older.sender?.id != m.sender?.id;
          final mine = m.sender?.id == meId;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (newDay) _DaySeparator(date: m.createdAt),
              MessageBubble(
                key: ValueKey(m.id),
                message: m,
                mine: mine,
                showAvatars: group,
                firstOfRun: firstOfRun,
                onLongPress: () =>
                    _showMessageActions(m, mine: mine, canWrite: canWrite),
                onReply: canWrite && !m.deleted && !m.isPending
                    ? () => _reply(m)
                    : null,
                onRetry: m.status == SendStatus.failed
                    ? () => _messages.retry(m.id)
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _top(Paged<Message> data) {
    if (data.loadingMore) return const LoadingView();
    if (data.loadMoreError != null) {
      return Center(
        child: TextButton(
          onPressed: _messages.loadMore,
          child: Text(
            '${errorMessage(data.loadMoreError)} · Retry',
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }
    return const SizedBox(height: 8);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DaySeparator extends StatelessWidget {
  final DateTime date;

  const _DaySeparator({required this.date});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: Text(
        dayLabel(date),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: context.muted,
        ),
      ),
    ),
  );
}

class _EndedBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.hairline, width: 0.5)),
      ),
      child: Text(
        'This room has ended',
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted),
      ),
    ),
  );
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final Message? replyTo;
  final Message? editing;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.replyTo,
    required this.editing,
    required this.onCancel,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final (String, String)? banner = switch ((editing, replyTo)) {
      (final e?, _) => ('Editing message', e.content),
      (_, final r?) => (
        'Replying to ${r.sender?.displayName ?? 'message'}',
        r.content,
      ),
      _ => null,
    };

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.hairline, width: 0.5)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (banner case (final title, final body))
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  children: [
                    Container(width: 3, height: 34, color: AppColors.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: onCancel,
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 4000,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: 'Message',
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: context.subtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final enabled = value.text.trim().isNotEmpty;
                    return IconButton(
                      onPressed: enabled ? onSend : null,
                      icon: Icon(
                        editing != null ? Icons.check_circle : Icons.send,
                        color: enabled ? AppColors.accent : context.muted,
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
