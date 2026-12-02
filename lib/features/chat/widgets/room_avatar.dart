import 'package:flutter/material.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';

/// The other person for private chats, an icon or initials otherwise.
class RoomAvatar extends StatelessWidget {
  final Room room;
  final String meId;
  final double size;

  const RoomAvatar({
    super.key,
    required this.room,
    required this.meId,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    if (room.isPrivate) {
      final other = room.otherParticipant(meId);
      return Avatar(
        url: other?.avatarUrl,
        name: other?.displayName ?? '',
        size: size,
      );
    }
    if (room.topic.isNotEmpty && !room.isTemporary) {
      return Avatar(url: null, name: room.topic, size: size);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: context.subtle, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(
        room.isTemporary ? Icons.timer_outlined : Icons.group_outlined,
        size: size * 0.48,
        color: context.muted,
      ),
    );
  }
}
