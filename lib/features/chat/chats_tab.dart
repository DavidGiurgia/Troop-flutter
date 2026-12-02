import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_actions.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/chat_room_screen.dart';
import 'package:zic_flutter/features/chat/create_room_screen.dart';
import 'package:zic_flutter/features/chat/friends_picker.dart';
import 'package:zic_flutter/features/chat/widgets/room_avatar.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// The Chats bottom tab.
class ChatsTab extends ConsumerStatefulWidget {
  const ChatsTab({super.key});

  @override
  ConsumerState<ChatsTab> createState() => _ChatsTabState();
}

class _ChatsTabState extends ConsumerState<ChatsTab> {
  /// Keeps relative times and countdowns fresh.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _newChat() => showActions(context, [
    SheetAction(
      icon: Icons.person_outline,
      label: 'New message',
      onTap: _newMessage,
    ),
    SheetAction(
      icon: Icons.group_outlined,
      label: 'New group',
      onTap: () => pushModal<void>(context, const CreateRoomScreen()),
    ),
    SheetAction(
      icon: Icons.timer_outlined,
      label: 'Temporary room',
      onTap: () =>
          pushModal<void>(context, const CreateRoomScreen(temporary: true)),
    ),
  ]);

  Future<void> _newMessage() async {
    final friend = await pickFriend(context);
    if (friend == null || !mounted) return;
    await openPrivateChat(context, ref, friend.id);
  }

  @override
  Widget build(BuildContext context) {
    final rooms = ref.watch(chatRoomsProvider);
    final meId = ref.watch(sessionUserIdProvider) ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          IconButton(
            tooltip: 'Join with a code',
            icon: const Icon(Icons.qr_code_2),
            onPressed: () => joinRoomByCode(context, ref),
          ),
          IconButton(
            tooltip: 'New chat',
            icon: const Icon(Icons.edit_square),
            onPressed: _newChat,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AsyncBody(
        value: rooms,
        onRetry: () => ref.invalidate(chatRoomsProvider),
        builder: (all) {
          final live = all.where((r) => !r.isExpired).toList();
          return RefreshIndicator(
            onRefresh: () => ref.read(chatRoomsProvider.notifier).refresh(),
            child: live.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      EmptyView(
                        icon: Icons.chat_bubble_outline,
                        title: 'No chats yet',
                        message:
                            'Message a friend, start a group, or open a temporary room.',
                        action: AppButton(
                          label: 'New chat',
                          icon: Icons.add,
                          compact: true,
                          onPressed: _newChat,
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: live.length,
                    itemBuilder: (context, i) =>
                        _RoomTile(room: live[i], meId: meId),
                  ),
          );
        },
      ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  final Room room;
  final String meId;

  const _RoomTile({required this.room, required this.meId});

  String _preview() {
    final last = room.lastMessage;
    if (last == null) {
      return room.isTemporary ? 'Temporary room' : 'No messages yet';
    }
    if (last.senderId == meId) return 'You: ${last.content}';
    if (room.isPrivate || last.senderName.isEmpty) return last.content;
    return '${last.senderName.split(' ').first}: ${last.content}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = room.unreadCount > 0;
    final time = room.lastMessage?.createdAt ?? room.lastActivityAt;

    return ListTile(
      onTap: () =>
          push<void>(context, ChatRoomScreen(roomId: room.id, initial: room)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: RoomAvatar(room: room, meId: meId, size: 50),
      title: Row(
        children: [
          Expanded(
            child: Text(
              room.title(meId),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            timeAgo(time),
            style: TextStyle(
              fontSize: 12,
              color: unread ? AppColors.accent : context.muted,
              fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            if (room.isTemporary && room.expiresAt != null) ...[
              _TimerChip(expiresAt: room.expiresAt!),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                _preview(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: unread ? context.foreground : context.muted,
                  fontWeight: unread ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  room.unreadCount > 99 ? '99+' : '${room.unreadCount}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TimerChip extends StatelessWidget {
  final DateTime expiresAt;

  const _TimerChip({required this.expiresAt});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: context.subtle,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 12, color: context.muted),
        const SizedBox(width: 3),
        Text(
          timeLeft(expiresAt),
          style: TextStyle(fontSize: 11, color: context.muted),
        ),
      ],
    ),
  );
}
