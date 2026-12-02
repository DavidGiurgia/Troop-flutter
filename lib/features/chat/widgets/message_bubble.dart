import 'package:flutter/material.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';

const _avatarSize = 28.0;

/// One chat message. Swipe right to reply, long-press for actions.
class MessageBubble extends StatelessWidget {
  final Message message;
  final bool mine;

  /// Group chats: show the avatar column at all.
  final bool showAvatars;

  /// First message of a run from the same sender: show name and avatar.
  final bool firstOfRun;

  final VoidCallback onLongPress;
  final VoidCallback? onReply;
  final VoidCallback? onRetry;

  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.showAvatars,
    required this.firstOfRun,
    required this.onLongPress,
    this.onReply,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final failed = message.status == SendStatus.failed;
    final bubbleColor = mine ? context.foreground : context.subtle;
    final textColor = mine ? context.background : context.foreground;
    final metaColor = mine
        ? context.background.withValues(alpha: 0.6)
        : context.muted;

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.75,
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: BoxDecoration(
        color: message.deleted ? Colors.transparent : bubbleColor,
        border: message.deleted ? Border.all(color: context.hairline) : null,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message.replyTo case final reply? when !message.deleted)
            _ReplyQuote(reply: reply, mine: mine),
          Text(
            message.deleted ? 'Message unsent' : message.content,
            style: TextStyle(
              fontSize: 15,
              height: 1.3,
              color: message.deleted ? context.muted : textColor,
              fontStyle: message.deleted ? FontStyle.italic : FontStyle.normal,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.edited && !message.deleted)
                Text(
                  'edited · ',
                  style: TextStyle(fontSize: 11, color: metaColor),
                ),
              Text(
                clockTime(message.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: message.deleted ? context.muted : metaColor,
                ),
              ),
              if (message.status == SendStatus.sending) ...[
                const SizedBox(width: 4),
                Icon(Icons.schedule, size: 12, color: metaColor),
              ],
            ],
          ),
        ],
      ),
    );

    Widget content = Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showAvatars && firstOfRun && !mine)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 2),
            child: Text(
              message.sender?.displayName ?? 'Unknown',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.muted,
              ),
            ),
          ),
        GestureDetector(
          onLongPress: onLongPress,
          onTap: failed ? onRetry : null,
          child: Opacity(
            opacity: message.status == SendStatus.sending ? 0.7 : 1,
            child: bubble,
          ),
        ),
        if (failed)
          GestureDetector(
            onTap: onRetry,
            child: Padding(
              padding: const EdgeInsets.only(top: 3, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.error_outline, size: 14, color: AppColors.danger),
                  SizedBox(width: 4),
                  Text(
                    'Not sent · Tap to retry',
                    style: TextStyle(fontSize: 12, color: AppColors.danger),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (showAvatars && !mine) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (firstOfRun)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Avatar(
                url: message.sender?.avatarUrl,
                name: message.sender?.displayName ?? '',
                size: _avatarSize,
              ),
            )
          else
            const SizedBox(width: _avatarSize),
          const SizedBox(width: 6),
          Flexible(child: content),
        ],
      );
    }

    final row = Padding(
      padding: EdgeInsets.fromLTRB(12, firstOfRun ? 8 : 2, 12, 0),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: content,
      ),
    );

    if (onReply == null) return row;
    return Dismissible(
      key: ValueKey('swipe-${message.id}'),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.25},
      confirmDismiss: (_) async {
        onReply!();
        return false;
      },
      background: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.reply, color: context.muted),
        ),
      ),
      child: row,
    );
  }
}

class _ReplyQuote extends StatelessWidget {
  final ReplyPreview reply;
  final bool mine;

  const _ReplyQuote({required this.reply, required this.mine});

  @override
  Widget build(BuildContext context) {
    final color = mine ? context.background : context.foreground;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: const Border(
          left: BorderSide(color: AppColors.accent, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            reply.senderName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          Text(
            reply.deleted ? 'Message unsent' : reply.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: color.withValues(alpha: 0.75),
              fontStyle: reply.deleted ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ],
      ),
    );
  }
}
