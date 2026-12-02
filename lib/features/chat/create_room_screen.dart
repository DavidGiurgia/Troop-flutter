import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/chat.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/chat_repository.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/chat_room_screen.dart';
import 'package:zic_flutter/features/chat/friends_picker.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';

const _durations = <(String, int)>[
  ('15 min', 15),
  ('1 hour', 60),
  ('6 hours', 6 * 60),
  ('24 hours', 24 * 60),
];

/// Creates a group or a temporary room, then opens it in place.
class CreateRoomScreen extends ConsumerStatefulWidget {
  final bool temporary;

  const CreateRoomScreen({super.key, this.temporary = false});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
  final _topic = TextEditingController();
  var _people = <UserSummary>[];
  int _duration = 60;
  bool _allowJoinCode = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _topic.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  bool get _canCreate {
    if (_creating || _topic.text.trim().isEmpty) return false;
    return widget.temporary || _people.isNotEmpty;
  }

  Future<void> _pickPeople() async {
    final picked = await pickFriends(context, selected: _people);
    if (picked != null && mounted) setState(() => _people = picked);
  }

  Future<void> _create() async {
    if (!_canCreate) return;
    FocusScope.of(context).unfocus();
    setState(() => _creating = true);
    final repo = ref.read(chatRepositoryProvider);
    final ids = _people.map((p) => p.id).toList();
    try {
      final Room room = widget.temporary
          ? await repo.createTemporary(
              topic: _topic.text.trim(),
              durationMinutes: _duration,
              allowJoinCode: _allowJoinCode,
              participantIds: ids,
            )
          : await repo.createGroup(_topic.text.trim(), ids);
      ref.read(chatRoomsProvider.notifier).upsert(room);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(roomId: room.id, initial: room),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final temporary = widget.temporary;
    return Scaffold(
      appBar: AppBar(
        title: Text(temporary ? 'Temporary room' : 'New group'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AppButton(
              label: 'Create',
              compact: true,
              loading: _creating,
              onPressed: _canCreate ? _create : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _topic,
              autofocus: true,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Topic',
                hintText: temporary
                    ? 'What is this room about?'
                    : 'Name your group',
              ),
            ),
          ),
          if (temporary) ...[
            const SectionLabel('Ends after'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, minutes) in _durations)
                    ChoiceChip(
                      label: Text(label),
                      selected: _duration == minutes,
                      showCheckmark: false,
                      selectedColor: context.foreground,
                      labelStyle: TextStyle(
                        color: _duration == minutes
                            ? context.background
                            : context.foreground,
                        fontWeight: FontWeight.w500,
                      ),
                      onSelected: (_) => setState(() => _duration = minutes),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _allowJoinCode,
              onChanged: (v) => setState(() => _allowJoinCode = v),
              title: const Text('Allow joining with a code'),
              subtitle: Text(
                'Anyone with the code can join until the room ends.',
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
            ),
          ],
          SectionLabel(
            temporary
                ? 'Invite friends (optional)'
                : 'People · ${_people.length}',
            trailing: TextButton.icon(
              onPressed: _pickPeople,
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const Text('Add'),
              style: TextButton.styleFrom(foregroundColor: context.foreground),
            ),
          ),
          if (_people.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                temporary
                    ? 'You can also share the join code later.'
                    : 'Add at least one friend.',
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _people)
                    InputChip(
                      avatar: Avatar(
                        url: p.avatarUrl,
                        name: p.displayName,
                        size: 24,
                      ),
                      label: Text(p.displayName),
                      onDeleted: () => setState(
                        () => _people = [
                          for (final x in _people)
                            if (x.id != p.id) x,
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
