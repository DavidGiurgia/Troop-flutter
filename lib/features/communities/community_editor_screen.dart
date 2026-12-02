import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/repositories/communities_repository.dart';
import 'package:zic_flutter/core/repositories/media_repository.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/communities/communities_providers.dart';
import 'package:zic_flutter/features/communities/community_screen.dart';
import 'package:zic_flutter/features/communities/widgets/community_widgets.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';

/// Returned by [CommunityEditorScreen] when the community was deleted.
const communityDeletedResult = 'deleted';

const _maxRules = 10;

/// Creates a community, or edits [community] when given.
class CommunityEditorScreen extends ConsumerStatefulWidget {
  final Community? community;

  const CommunityEditorScreen({super.key, this.community});

  @override
  ConsumerState<CommunityEditorScreen> createState() =>
      _CommunityEditorScreenState();
}

class _CommunityEditorScreenState extends ConsumerState<CommunityEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  final List<TextEditingController> _rules = [];

  late JoinPolicy _joinPolicy;
  late bool _onlyAdminsCanPost;
  late bool _allowAnonymousPosts;

  /// Banner uploaded in this session (not yet saved).
  MediaItem? _newBanner;
  bool _removeBanner = false;
  bool _uploading = false;
  bool _saving = false;
  bool _deleting = false;

  /// Uploads that must be discarded if they never get saved.
  final List<MediaItem> _unsaved = [];

  late final MediaRepository _media;

  bool get _isEdit => widget.community != null;

  @override
  void initState() {
    super.initState();
    _media = ref.read(mediaRepositoryProvider);
    final c = widget.community;
    _name = TextEditingController(text: c?.name ?? '');
    _description = TextEditingController(text: c?.description ?? '');
    for (final rule in c?.rules ?? const <String>[]) {
      _rules.add(TextEditingController(text: rule));
    }
    _joinPolicy = c?.joinPolicy ?? JoinPolicy.open;
    _onlyAdminsCanPost = c?.onlyAdminsCanPost ?? false;
    _allowAnonymousPosts = c?.allowAnonymousPosts ?? true;
  }

  @override
  void dispose() {
    if (_unsaved.isNotEmpty) {
      _media.discard(List.of(_unsaved));
    }
    _name.dispose();
    _description.dispose();
    for (final r in _rules) {
      r.dispose();
    }
    super.dispose();
  }

  String? get _bannerUrl {
    if (_newBanner != null) return _newBanner!.url;
    if (_removeBanner) return null;
    return widget.community?.bannerUrl;
  }

  Future<void> _pickBanner() async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 88,
      );
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final items = await _media.upload([file], kind: UploadKind.banners);
      if (items.isEmpty) return;
      final previous = _newBanner;
      _unsaved.add(items.first);
      if (previous != null) {
        _unsaved.remove(previous);
        _media.discard([previous]);
      }
      if (!mounted) return;
      setState(() {
        _newBanner = items.first;
        _removeBanner = false;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _clearBanner() {
    final previous = _newBanner;
    if (previous != null) {
      _unsaved.remove(previous);
      _media.discard([previous]);
    }
    setState(() {
      _newBanner = null;
      _removeBanner = widget.community?.bannerUrl != null;
    });
  }

  void _addRule() {
    if (_rules.length >= _maxRules) return;
    setState(() => _rules.add(TextEditingController()));
  }

  void _removeRule(int index) {
    final controller = _rules.removeAt(index);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }

  CommunityInput _input() {
    final rules = [
      for (final r in _rules)
        if (r.text.trim().isNotEmpty) r.text.trim(),
    ];
    return CommunityInput(
      name: _name.text.trim(),
      description: _description.text.trim(),
      joinPolicy: _joinPolicy,
      onlyAdminsCanPost: _onlyAdminsCanPost,
      allowAnonymousPosts: _allowAnonymousPosts,
      rules: rules,
      banner: _newBanner,
      removeBanner: _removeBanner && _newBanner == null,
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final actions = ref.read(communityActionsProvider);
    try {
      final input = _input();
      final community = _isEdit
          ? await actions.update(widget.community!.id, input)
          : await actions.create(input);
      _unsaved.clear(); // the banner now belongs to the community
      if (!mounted) return;
      if (_isEdit) {
        showToast(context, 'Community updated');
        Navigator.pop(context, community);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => CommunityScreen(communityId: community.id),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final c = widget.community!;
    final ok = await confirm(
      context,
      title: 'Delete ${c.name}?',
      message:
          'All of its posts will be deleted for everyone. This can\'t be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    final done = await runGuarded(
      context,
      () => ref.read(communityActionsProvider).delete(c.id),
    );
    if (!mounted) return;
    if (done) {
      showToast(context, 'Community deleted');
      Navigator.pop(context, communityDeletedResult);
    } else {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _uploading || _deleting;
    final isCreator = widget.community?.myRole == CommunityRole.creator;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: busy ? null : () => Navigator.pop(context),
          ),
          title: Text(_isEdit ? 'Edit community' : 'New community'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: AppButton(
                  label: _isEdit ? 'Save' : 'Create',
                  compact: true,
                  loading: _saving,
                  onPressed: _uploading || _deleting ? null : _save,
                ),
              ),
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 48),
            children: [
              _bannerPicker(context),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      maxLength: 50,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Name'),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.length < 3) return 'At least 3 characters';
                        if (t.length > 50) return 'At most 50 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _description,
                      maxLength: 500,
                      minLines: 2,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) => (v?.trim().length ?? 0) > 500
                          ? 'At most 500 characters'
                          : null,
                    ),
                  ],
                ),
              ),
              const SectionLabel('Who can join'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<JoinPolicy>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: JoinPolicy.open,
                      icon: Icon(Icons.public, size: 18),
                      label: Text('Open'),
                    ),
                    ButtonSegment(
                      value: JoinPolicy.approval,
                      icon: Icon(Icons.lock_outline, size: 18),
                      label: Text('Approval'),
                    ),
                  ],
                  selected: {_joinPolicy},
                  onSelectionChanged: (s) =>
                      setState(() => _joinPolicy = s.first),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  _joinPolicy == JoinPolicy.open
                      ? 'Anyone can join and read posts.'
                      : 'Admins approve new members. Only members can read posts.',
                  style: TextStyle(color: context.muted, fontSize: 13),
                ),
              ),
              const SectionLabel('Posting'),
              SwitchListTile(
                value: _onlyAdminsCanPost,
                onChanged: (v) => setState(() => _onlyAdminsCanPost = v),
                title: const Text('Only admins can post'),
                subtitle: Text(
                  'Members can still reply.',
                  style: TextStyle(color: context.muted, fontSize: 13),
                ),
              ),
              SwitchListTile(
                value: _allowAnonymousPosts,
                onChanged: (v) => setState(() => _allowAnonymousPosts = v),
                title: const Text('Allow anonymous posts'),
              ),
              SectionLabel(
                'Rules (${_rules.length}/$_maxRules)',
                trailing: _rules.length < _maxRules
                    ? TextButton.icon(
                        onPressed: _addRule,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add'),
                      )
                    : null,
              ),
              if (_rules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'No rules yet.',
                    style: TextStyle(color: context.muted, fontSize: 14),
                  ),
                ),
              for (var i = 0; i < _rules.length; i++)
                Padding(
                  key: ObjectKey(_rules[i]),
                  padding: const EdgeInsets.fromLTRB(16, 0, 4, 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(color: context.muted),
                        ),
                      ),
                      Expanded(
                        child: TextFormField(
                          controller: _rules[i],
                          maxLength: 200,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Be kind',
                            counterText: '',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove rule',
                        icon: Icon(
                          Icons.remove_circle_outline,
                          color: context.muted,
                        ),
                        onPressed: () => _removeRule(i),
                      ),
                    ],
                  ),
                ),
              if (_isEdit && isCreator) ...[
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppButton(
                    label: 'Delete community',
                    icon: Icons.delete_outline,
                    variant: ButtonVariant.danger,
                    expand: true,
                    loading: _deleting,
                    onPressed: _saving || _uploading ? null : _delete,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _bannerPicker(BuildContext context) {
    final url = _bannerUrl;
    return Stack(
      children: [
        GestureDetector(
          onTap: _uploading ? null : _pickBanner,
          child: CommunityBanner(url: url),
        ),
        if (_uploading)
          const Positioned.fill(
            child: ColoredBox(
              color: Colors.black38,
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        Positioned(
          right: 12,
          bottom: 12,
          child: Row(
            children: [
              if (url != null && !_uploading)
                _BannerAction(
                  icon: Icons.delete_outline,
                  tooltip: 'Remove banner',
                  onTap: _clearBanner,
                ),
              const SizedBox(width: 8),
              _BannerAction(
                icon: Icons.photo_camera_outlined,
                tooltip: url == null ? 'Add banner' : 'Change banner',
                onTap: _uploading ? null : _pickBanner,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BannerAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _BannerAction({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black54,
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon, color: Colors.white, size: 20),
      onPressed: onTap,
    ),
  );
}
