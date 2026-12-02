import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/repositories/media_repository.dart';
import 'package:zic_flutter/core/repositories/posts_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/state/my_communities.dart';
import 'package:zic_flutter/core/state/paged.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

const _maxMedia = 10;
const _maxCaption = 2000;
const _maxFileBytes = 100 * 1024 * 1024;

enum _Attachment { none, media, poll, link }

/// Writes a post, a community post or a reply. Pops with the created post.
class ComposerScreen extends ConsumerStatefulWidget {
  /// Preselects a community as the audience.
  final String? communityId;

  /// Writes a reply to this post (audience follows the parent).
  final Post? replyTo;

  const ComposerScreen({super.key, this.communityId, this.replyTo});

  @override
  ConsumerState<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends ConsumerState<ComposerScreen> {
  final _caption = TextEditingController();
  final _link = TextEditingController();
  final _pollOptions = [TextEditingController(), TextEditingController()];
  final _files = <XFile>[];

  _Attachment _attachment = _Attachment.none;
  late String? _communityId = widget.communityId;
  bool _anonymous = false;
  bool _posting = false;
  double? _uploadProgress;

  bool get _isReply => widget.replyTo != null;

  @override
  void initState() {
    super.initState();
    for (final c in [_caption, _link, ..._pollOptions]) {
      c.addListener(_changed);
    }
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final c in [_caption, _link, ..._pollOptions]) {
      c.dispose();
    }
    super.dispose();
  }

  Community? _community(List<Community> mine) {
    for (final c in mine) {
      if (c.id == _communityId) return c;
    }
    return null;
  }

  bool get _canSubmit {
    if (_posting) return false;
    if (_caption.text.length > _maxCaption) return false;
    return switch (_attachment) {
      _Attachment.none => _caption.text.trim().isNotEmpty,
      _Attachment.media => _files.isNotEmpty,
      _Attachment.poll =>
        _pollOptions.where((c) => c.text.trim().isNotEmpty).length >= 2,
      _Attachment.link => Uri.tryParse(_link.text.trim())?.hasAuthority == true,
    };
  }

  Future<void> _pickMedia() async {
    final room = _maxMedia - _files.length;
    if (room <= 0) return;
    try {
      final picked = await ImagePicker().pickMultipleMedia(
        limit: room > 1 ? room : null,
        imageQuality: 85,
        maxWidth: 2160,
      );
      if (picked.isEmpty) return;
      final accepted = <XFile>[];
      for (final f in picked.take(room)) {
        if (await f.length() > _maxFileBytes) {
          if (mounted) showToast(context, '${f.name} is larger than 100 MB');
          continue;
        }
        accepted.add(f);
      }
      setState(() {
        _files.addAll(accepted);
        if (_files.isNotEmpty) _attachment = _Attachment.media;
      });
    } catch (e) {
      if (mounted) showToast(context, "Couldn't open your photos");
    }
  }

  void _setAttachment(_Attachment value) {
    setState(() {
      if (_attachment == value) {
        _attachment = _Attachment.none;
        if (value == _Attachment.media) _files.clear();
      } else {
        _attachment = value;
        if (value != _Attachment.media) _files.clear();
      }
    });
    if (value == _Attachment.media && _attachment == _Attachment.media) {
      _pickMedia();
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    FocusScope.of(context).unfocus();
    setState(() => _posting = true);

    final media = ref.read(mediaRepositoryProvider);
    var uploaded = <MediaItem>[];
    try {
      if (_attachment == _Attachment.media) {
        setState(() => _uploadProgress = 0);
        uploaded = await media.upload(
          _files,
          onProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
        );
      }
      final type = switch (_attachment) {
        _Attachment.none => PostType.text,
        _Attachment.media => PostType.media,
        _Attachment.poll => PostType.poll,
        _Attachment.link => PostType.link,
      };
      final post = await ref
          .read(postsRepositoryProvider)
          .create(
            PostDraft(
              type: type,
              caption: _caption.text.trim(),
              anonymous: _anonymous,
              communityId: _isReply ? null : _communityId,
              parentId: widget.replyTo?.id,
              media: uploaded,
              pollOptions: [
                for (final c in _pollOptions)
                  if (c.text.trim().isNotEmpty) c.text.trim(),
              ],
              linkUrl: _link.text.trim(),
            ),
          );
      _insertEverywhere(post);
      if (mounted) Navigator.pop(context, post);
    } catch (e) {
      media.discard(uploaded);
      if (mounted) {
        setState(() {
          _posting = false;
          _uploadProgress = null;
        });
        showToast(context, errorMessage(e));
      }
    }
  }

  /// Shows the new post in every list that is open right now.
  void _insertEverywhere(Post post) {
    ref.read(postStoreProvider.notifier).added(post);
    final parentId = post.parentId;
    if (parentId != null) {
      if (ref.exists(repliesProvider(parentId))) {
        ref.read(repliesProvider(parentId).notifier).append(post.id);
      }
      return;
    }
    void prependTo(
      ProviderBase<Object?> list,
      ProviderListenable<PagedNotifier<String, dynamic>> notifier,
    ) {
      if (ref.exists(list)) ref.read(notifier).prepend(post.id);
    }

    final community = post.community;
    if (community != null) {
      final list = communityPostsProvider(community.id);
      prependTo(list, list.notifier);
    } else {
      final friends = feedProvider(FeedScope.friends);
      prependTo(friends, friends.notifier);
    }
    final all = feedProvider(FeedScope.all);
    prependTo(all, all.notifier);
    final meId = ref.read(sessionUserIdProvider);
    if (meId != null) {
      final mine = userPostsProvider((
        userId: meId,
        filter: ProfileFilter.posts,
      ));
      prependTo(mine, mine.notifier);
    }
  }

  Future<void> _pickAudience(List<Community> mine) async {
    final postable = mine.where((c) => c.canPost).toList();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: const Text('Friends'),
                subtitle: const Text('Your friends see it in their feed'),
                trailing: _communityId == null ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(sheet, ''),
              ),
              for (final c in postable)
                ListTile(
                  leading: Avatar(url: c.bannerUrl, name: c.name, size: 36),
                  title: Text(c.name),
                  subtitle: Text('${c.memberCount} members'),
                  trailing: _communityId == c.id
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(sheet, c.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    setState(() {
      _communityId = chosen.isEmpty ? null : chosen;
      final community = _community(mine);
      if (community != null && !community.allowAnonymousPosts) {
        _anonymous = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final mine = ref.watch(myCommunitiesProvider).valueOrNull ?? const [];
    final community = _community(mine);
    final anonymousAllowed = community?.allowAnonymousPosts ?? true;
    final remaining = _maxCaption - _caption.text.length;

    return PopScope(
      canPop: !_posting,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _posting ? null : () => Navigator.pop(context),
          ),
          title: Text(_isReply ? 'Reply' : 'New post'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AppButton(
                label: _isReply ? 'Reply' : 'Post',
                compact: true,
                loading: _posting,
                onPressed: _canSubmit ? _submit : null,
              ),
            ),
          ],
          bottom: _uploadProgress == null
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(2),
                  child: LinearProgressIndicator(
                    value: _uploadProgress,
                    minHeight: 2,
                  ),
                ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (widget.replyTo != null)
                    _ReplyContext(post: widget.replyTo!),
                  if (!_isReply)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _Chip(
                        icon: community == null
                            ? Icons.people_outline
                            : Icons.groups_outlined,
                        label: community?.name ?? 'Friends',
                        onTap: _posting ? null : () => _pickAudience(mine),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _anonymous || me == null
                          ? const Avatar.anonymous(size: 40)
                          : Avatar(
                              url: me.avatarUrl,
                              name: me.displayName,
                              size: 40,
                            ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _anonymous
                                  ? 'Anonymous'
                                  : (me?.displayName ?? ''),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextField(
                              controller: _caption,
                              autofocus: true,
                              enabled: !_posting,
                              maxLines: null,
                              minLines: 2,
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              style: const TextStyle(fontSize: 16),
                              decoration: InputDecoration(
                                hintText: _isReply
                                    ? 'Write your reply...'
                                    : "What's happening?",
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_attachment == _Attachment.media && _files.isNotEmpty)
                    _MediaStrip(
                      files: _files,
                      onRemove: _posting
                          ? null
                          : (i) => setState(() {
                              _files.removeAt(i);
                              if (_files.isEmpty) {
                                _attachment = _Attachment.none;
                              }
                            }),
                      onAdd: _files.length < _maxMedia && !_posting
                          ? _pickMedia
                          : null,
                    ),
                  if (_attachment == _Attachment.poll) _pollEditor(),
                  if (_attachment == _Attachment.link)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextField(
                        controller: _link,
                        enabled: !_posting,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          hintText: 'https://',
                          prefixIcon: Icon(Icons.link, size: 20),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _Toolbar(
              attachment: _attachment,
              enabled: !_posting,
              anonymous: _anonymous,
              anonymousAllowed: anonymousAllowed,
              remaining: remaining,
              onMedia: () => _setAttachment(_Attachment.media),
              onPoll: () => _setAttachment(_Attachment.poll),
              onLink: () => _setAttachment(_Attachment.link),
              onAnonymous: (v) => setState(() => _anonymous = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pollEditor() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          for (var i = 0; i < _pollOptions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: _pollOptions[i],
                enabled: !_posting,
                maxLength: 80,
                decoration: InputDecoration(
                  hintText: 'Option ${i + 1}',
                  counterText: '',
                  suffixIcon: _pollOptions.length > 2
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _pollOptions.removeAt(i).dispose();
                          }),
                        )
                      : null,
                ),
              ),
            ),
          if (_pollOptions.length < 4)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _pollOptions.add(
                    TextEditingController()..addListener(_changed),
                  );
                }),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add option'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReplyContext extends StatelessWidget {
  final Post post;

  const _ReplyContext({required this.post});

  @override
  Widget build(BuildContext context) {
    final name = post.anonymous && !post.isMine
        ? 'Anonymous'
        : (post.author?.displayName ?? 'Anonymous');
    final text = post.caption.isNotEmpty
        ? post.caption
        : switch (post.type) {
            PostType.media => '[media]',
            PostType.poll => '[poll]',
            PostType.link => post.link?.url ?? '[link]',
            PostType.text => '',
          };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.subtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Replying to $name',
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
          if (text.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _Chip({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    ),
  );
}

class _MediaStrip extends StatelessWidget {
  final List<XFile> files;
  final void Function(int index)? onRemove;
  final VoidCallback? onAdd;

  const _MediaStrip({required this.files, this.onRemove, this.onAdd});

  bool _isVideo(XFile f) =>
      (f.mimeType ?? lookupMimeType(f.name) ?? '').startsWith('video/');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 120,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: files.length + (onAdd != null ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            if (i == files.length) {
              return InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.hairline),
                  ),
                  child: const Icon(Icons.add),
                ),
              );
            }
            final file = files[i];
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 96,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _isVideo(file)
                        ? Container(
                            color: Colors.black87,
                            child: const Icon(
                              Icons.videocam,
                              color: Colors.white70,
                            ),
                          )
                        : _LocalImage(file: file),
                    if (onRemove != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => onRemove!(i),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Thumbnail of a picked file (works on web and mobile).
class _LocalImage extends StatelessWidget {
  final XFile file;

  const _LocalImage({required this.file});

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return Image.network(file.path, fit: BoxFit.cover);
    return FutureBuilder<Uint8List>(
      future: file.readAsBytes(),
      builder: (context, snap) => snap.hasData
          ? Image.memory(snap.data!, fit: BoxFit.cover, cacheWidth: 300)
          : Container(color: context.subtle),
    );
  }
}

class _Toolbar extends StatelessWidget {
  final _Attachment attachment;
  final bool enabled;
  final bool anonymous;
  final bool anonymousAllowed;
  final int remaining;
  final VoidCallback onMedia;
  final VoidCallback onPoll;
  final VoidCallback onLink;
  final ValueChanged<bool> onAnonymous;

  const _Toolbar({
    required this.attachment,
    required this.enabled,
    required this.anonymous,
    required this.anonymousAllowed,
    required this.remaining,
    required this.onMedia,
    required this.onPoll,
    required this.onLink,
    required this.onAnonymous,
  });

  @override
  Widget build(BuildContext context) {
    Widget tool(
      IconData icon,
      _Attachment kind,
      VoidCallback onTap,
      String tip,
    ) => IconButton(
      tooltip: tip,
      onPressed: enabled ? onTap : null,
      icon: Icon(
        icon,
        color: attachment == kind ? AppColors.accent : context.foreground,
      ),
    );

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.hairline, width: 0.5)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            tool(
              Icons.photo_library_outlined,
              _Attachment.media,
              onMedia,
              'Photos & videos',
            ),
            tool(Icons.poll_outlined, _Attachment.poll, onPoll, 'Poll'),
            tool(Icons.link, _Attachment.link, onLink, 'Link'),
            const Spacer(),
            if (remaining < 200)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  '$remaining',
                  style: TextStyle(
                    fontSize: 13,
                    color: remaining < 0 ? AppColors.danger : context.muted,
                  ),
                ),
              ),
            if (anonymousAllowed) ...[
              Icon(Icons.masks_outlined, size: 18, color: context.muted),
              const SizedBox(width: 4),
              Text(
                'Anonymous',
                style: TextStyle(fontSize: 13, color: context.muted),
              ),
              Transform.scale(
                scale: 0.8,
                child: Switch(
                  value: anonymous,
                  onChanged: enabled ? onAnonymous : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
