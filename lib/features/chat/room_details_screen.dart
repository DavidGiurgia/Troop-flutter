import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/chat_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/friends_picker.dart';
import 'package:zic_flutter/features/chat/widgets/room_avatar.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';

/// Room info and management. Pops with `true` when the user left or deleted
/// the room, so the chat screen closes too.
class RoomDetailsScreen extends ConsumerStatefulWidget {
  final String roomId;
  final Room initial;

  const RoomDetailsScreen({
    super.key,
    required this.roomId,
    required this.initial,
  });

  @override
  ConsumerState<RoomDetailsScreen> createState() => _RoomDetailsScreenState();
}

class _RoomDetailsScreenState extends ConsumerState<RoomDetailsScreen> {
  late Room _latest = widget.initial;
  bool _busy = false;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  /// Runs a room-changing call and stores the result.
  Future<void> _apply(Future<Room> Function() call) async {
    if (_busy) return;
    setState(() => _busy = true);
    await runGuarded(context, () async {
      final room = await call();
      ref.read(chatRoomsProvider.notifier).upsert(room);
      if (mounted) setState(() => _latest = room);
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _editTopic(Room room) async {
    final topic = await showDialog<String>(
      context: context,
      builder: (_) => _TopicDialog(initial: room.topic),
    );
    if (topic == null || topic.isEmpty || topic == room.topic) return;
    await _apply(() => _repo.update(room.id, topic: topic));
  }

  Future<void> _addPeople(Room room) async {
    final picked = await pickFriends(
      context,
      excludeIds: room.participants.map((p) => p.id).toSet(),
      doneLabel: 'Add',
    );
    if (picked == null || picked.isEmpty) return;
    await _apply(
      () => _repo.addParticipants(room.id, picked.map((p) => p.id).toList()),
    );
  }

  Future<void> _removePerson(Room room, UserSummary user) async {
    final ok = await confirm(
      context,
      title: 'Remove ${user.displayName}?',
      message: 'They will no longer see this chat.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _apply(() => _repo.removeParticipant(room.id, user.id));
  }

  Future<void> _leaveOrDelete(Room room, {required bool delete}) async {
    final ok = await confirm(
      context,
      title: delete ? 'Delete this chat?' : 'Leave this chat?',
      message: delete
          ? 'All messages will be deleted for everyone.'
          : "You won't get its messages anymore.",
      confirmLabel: delete ? 'Delete' : 'Leave',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final done = await runGuarded(
      context,
      () => delete ? _repo.delete(room.id) : _repo.leave(room.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!done) return;
    ref.read(chatRoomsProvider.notifier).remove(room.id);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final meId = ref.watch(sessionUserIdProvider) ?? '';
    final room = ref.watch(chatRoomProvider(widget.roomId)) ?? _latest;
    final isCreator = room.creatorId == meId;
    final managed = !room.isPrivate;
    final expired = room.isExpired;

    final participants = [...room.participants]
      ..sort((a, b) {
        if (a.id == room.creatorId) return -1;
        if (b.id == room.creatorId) return 1;
        return a.displayName.toLowerCase().compareTo(
          b.displayName.toLowerCase(),
        );
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Details'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const SizedBox(height: 8),
          Center(
            child: RoomAvatar(room: room, meId: meId, size: 80),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    room.title(meId),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (managed && isCreator && !expired)
                  IconButton(
                    tooltip: 'Edit topic',
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: context.muted,
                    ),
                    onPressed: () => _editTopic(room),
                  ),
              ],
            ),
          ),
          Center(
            child: Text(switch (room.type) {
              RoomType.private => 'Private chat',
              RoomType.group =>
                'Group · ${plural(room.participants.length, 'member')}',
              RoomType.temporary =>
                'Temporary room · ${room.expiresAt == null ? '' : (expired ? 'ended' : 'ends ${timeLeft(room.expiresAt!)}')}',
            }, style: TextStyle(color: context.muted, fontSize: 13)),
          ),
          if (room.isTemporary && !expired) ..._joinCode(room, isCreator),
          SectionLabel(
            room.isPrivate ? 'People' : 'Members · ${room.participants.length}',
            trailing: managed && !expired
                ? TextButton.icon(
                    onPressed: _busy ? null : () => _addPeople(room),
                    icon: const Icon(Icons.person_add_alt, size: 18),
                    label: const Text('Add'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.foreground,
                    ),
                  )
                : null,
          ),
          for (final p in participants)
            UserTile(
              user: p,
              subtitle: [
                '@${p.username}',
                if (p.id == room.creatorId && managed) 'creator',
                if (p.id == meId) 'you',
              ].join(' · '),
              trailing: managed && isCreator && p.id != meId && !expired
                  ? IconButton(
                      tooltip: 'Remove',
                      icon: Icon(
                        Icons.remove_circle_outline,
                        color: context.muted,
                      ),
                      onPressed: _busy ? null : () => _removePerson(room, p),
                    )
                  : null,
            ),
          const SizedBox(height: 16),
          const Divider(),
          if (managed)
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.danger),
              title: const Text(
                'Leave chat',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: _busy ? null : () => _leaveOrDelete(room, delete: false),
            ),
          if (room.isPrivate || isCreator)
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: AppColors.danger,
              ),
              title: const Text(
                'Delete chat',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: _busy ? null : () => _leaveOrDelete(room, delete: true),
            ),
        ],
      ),
    );
  }

  List<Widget> _joinCode(Room room, bool isCreator) {
    final code = room.joinCode;
    return [
      const SectionLabel('Join code'),
      if (code != null)
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: Text(
            code,
            style: TextStyle(
              fontSize: 20,
              letterSpacing: 4,
              fontWeight: FontWeight.w600,
              color: room.allowJoinCode ? context.foreground : context.muted,
            ),
          ),
          subtitle: Text(
            room.allowJoinCode
                ? 'Anyone with this code can join'
                : 'Joining with the code is off',
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
          trailing: IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              showToast(context, 'Code copied');
            },
          ),
        ),
      if (isCreator)
        SwitchListTile(
          value: room.allowJoinCode,
          title: const Text('Allow joining with the code'),
          onChanged: _busy
              ? null
              : (v) => _apply(() => _repo.update(room.id, allowJoinCode: v)),
        ),
    ];
  }
}

class _TopicDialog extends StatefulWidget {
  final String initial;

  const _TopicDialog({required this.initial});

  @override
  State<_TopicDialog> createState() => _TopicDialogState();
}

class _TopicDialogState extends State<_TopicDialog> {
  late final _topic = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _topic.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(
      'Topic',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
    content: TextField(
      controller: _topic,
      autofocus: true,
      maxLength: 100,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _save,
        child: const Text(
          'Save',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}
