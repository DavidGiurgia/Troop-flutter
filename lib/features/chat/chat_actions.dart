import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/repositories/chat_repository.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/chat_room_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

/// Opens (creating if needed) the private chat with [userId]. Private chats
/// are friends-only: the API's error is shown otherwise.
Future<void> openPrivateChat(
  BuildContext context,
  WidgetRef ref,
  String userId,
) async {
  final Room room;
  try {
    room = await ref.read(chatRepositoryProvider).openPrivate(userId);
  } catch (e) {
    if (context.mounted) showError(context, e);
    return;
  }
  ref.read(chatRoomsProvider.notifier).upsert(room);
  if (!context.mounted) return;
  await push<void>(context, ChatRoomScreen(roomId: room.id, initial: room));
}

/// Opens a room the user just created or joined.
Future<void> openRoom(BuildContext context, WidgetRef ref, Room room) async {
  ref.read(chatRoomsProvider.notifier).upsert(room);
  await push<void>(context, ChatRoomScreen(roomId: room.id, initial: room));
}

/// Asks for a join code, previews the room, then joins it.
Future<void> joinRoomByCode(BuildContext context, WidgetRef ref) async {
  final code = await showDialog<String>(
    context: context,
    builder: (_) => const _CodeDialog(),
  );
  if (code == null || code.trim().isEmpty || !context.mounted) return;

  final repo = ref.read(chatRepositoryProvider);
  final RoomPreview preview;
  try {
    preview = await repo.previewByCode(code);
  } catch (e) {
    if (context.mounted) showError(context, e);
    return;
  }
  if (!context.mounted) return;

  final details = [
    plural(preview.participantCount, 'participant'),
    if (preview.expiresAt case final expires?) 'ends ${timeLeft(expires)}',
  ].join(' · ');
  final ok = await confirm(
    context,
    title: preview.topic.isEmpty
        ? 'Join this chat?'
        : 'Join "${preview.topic}"?',
    message: details,
    confirmLabel: 'Join',
  );
  if (!ok || !context.mounted) return;

  try {
    final room = await repo.joinByCode(code);
    if (context.mounted) await openRoom(context, ref, room);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog();

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _code.text.trim().toUpperCase());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(
      'Join with a code',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
    content: TextField(
      controller: _code,
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.go,
      maxLength: 12,
      decoration: const InputDecoration(hintText: 'ABC123', counterText: ''),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _submit,
        child: const Text(
          'Continue',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}
