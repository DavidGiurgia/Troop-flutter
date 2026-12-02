import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/auth_repository.dart';
import 'package:zic_flutter/core/repositories/media_repository.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/auth/register_screen.dart'
    show usernamePattern, validateUsername;
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

const _bioMax = 160;

enum _Availability { unchanged, unknown, checking, available, taken }

/// Edits the signed-in user's avatar, name, username and bio.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final Me _initial;
  late final MediaRepository _media;
  late final TextEditingController _fullname;
  late final TextEditingController _username;
  late final TextEditingController _bio;

  /// A freshly uploaded avatar, not yet saved.
  MediaItem? _newAvatar;
  bool _removeAvatar = false;
  bool _uploading = false;
  bool _saving = false;
  bool _saved = false;

  Timer? _debounce;
  _Availability _availability = _Availability.unchanged;

  @override
  void initState() {
    super.initState();
    _initial = ref.read(meProvider)!;
    _media = ref.read(mediaRepositoryProvider);
    _fullname = TextEditingController(text: _initial.fullname);
    _username = TextEditingController(text: _initial.username);
    _bio = TextEditingController(text: _initial.bio);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Closed without saving: drop the orphaned upload.
    if (!_saved && _newAvatar != null) {
      _media.discard([_newAvatar!]);
    }
    _fullname.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  String get _normalizedUsername => _username.text.trim().toLowerCase();

  bool get _dirty =>
      _newAvatar != null ||
      _removeAvatar ||
      _fullname.text.trim() != _initial.fullname ||
      _normalizedUsername != _initial.username ||
      _bio.text.trim() != _initial.bio.trim();

  void _onUsernameChanged(String _) {
    _debounce?.cancel();
    final username = _normalizedUsername;
    if (username == _initial.username) {
      setState(() => _availability = _Availability.unchanged);
      return;
    }
    if (!usernamePattern.hasMatch(username)) {
      setState(() => _availability = _Availability.unknown);
      return;
    }
    setState(() => _availability = _Availability.checking);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final ok = await ref
            .read(authRepositoryProvider)
            .isUsernameAvailable(username);
        if (!mounted || _normalizedUsername != username) return;
        setState(
          () => _availability = ok
              ? _Availability.available
              : _Availability.taken,
        );
      } catch (_) {
        if (mounted) setState(() => _availability = _Availability.unknown);
      }
    });
  }

  Future<void> _pickAvatar() async {
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (picked == null || !mounted) return;

    var file = picked;
    if (!kIsWeb) {
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        maxWidth: 1024,
        maxHeight: 1024,
        compressQuality: 90,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop photo',
            lockAspectRatio: true,
            hideBottomControls: true,
            cropStyle: CropStyle.circle,
            aspectRatioPresets: [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(
            title: 'Crop photo',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
            aspectRatioPickerButtonHidden: true,
            cropStyle: CropStyle.circle,
            aspectRatioPresets: [CropAspectRatioPreset.square],
          ),
        ],
      );
      if (cropped == null || !mounted) return;
      file = XFile(cropped.path, mimeType: 'image/jpeg', name: 'avatar.jpg');
    }

    setState(() => _uploading = true);
    try {
      final items = await _media.upload([file], kind: UploadKind.avatars);
      if (items.isEmpty) return;
      final previous = _newAvatar;
      if (!mounted) {
        _media.discard(items);
        return;
      }
      setState(() {
        _newAvatar = items.first;
        _removeAvatar = false;
      });
      if (previous != null) {
        _media.discard([previous]);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _clearAvatar() {
    final previous = _newAvatar;
    setState(() {
      _newAvatar = null;
      _removeAvatar = _initial.avatarUrl != null;
    });
    if (previous != null) _media.discard([previous]);
  }

  void _avatarMenu() {
    final hasAvatar =
        _newAvatar != null || (!_removeAvatar && _initial.avatarUrl != null);
    showActions(context, [
      SheetAction(
        icon: Icons.photo_library_outlined,
        label: hasAvatar ? 'Change photo' : 'Choose photo',
        onTap: _pickAvatar,
      ),
      if (hasAvatar)
        SheetAction(
          icon: Icons.delete_outline,
          label: 'Remove photo',
          destructive: true,
          onTap: _clearAvatar,
        ),
    ]);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_availability == _Availability.taken) {
      showToast(context, 'That username is taken');
      return;
    }
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    final fullname = _fullname.text.trim();
    final username = _normalizedUsername;
    final bio = _bio.text.trim();
    try {
      final me = await ref
          .read(usersRepositoryProvider)
          .updateMe(
            fullname: fullname != _initial.fullname ? fullname : null,
            username: username != _initial.username ? username : null,
            bio: bio != _initial.bio.trim() ? bio : null,
            avatar: _newAvatar,
            removeAvatar: _removeAvatar,
          );
      _saved = true;
      ref.read(sessionProvider.notifier).setMe(me);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  /// Back/close with unsaved changes. Navigator.pop ignores PopScope;
  /// dispose() discards an unsaved upload.
  Future<void> _onPopBlocked() async {
    if (_saving) return;
    final discard = await confirm(
      context,
      title: 'Discard changes?',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = _newAvatar?.url ??
        (_removeAvatar ? null : _initial.avatarUrl);
    final busy = _saving || _uploading;

    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('Edit profile'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AppButton(
                label: 'Save',
                compact: true,
                loading: _saving,
                onPressed: busy ? null : _save,
              ),
            ),
          ],
        ),
        body: Form(
          key: _form,
          onChanged: () => setState(() {}),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Center(
                child: GestureDetector(
                  onTap: busy ? null : _avatarMenu,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Avatar(
                        url: avatarUrl,
                        name: _fullname.text.trim().isEmpty
                            ? _initial.displayName
                            : _fullname.text.trim(),
                        size: 104,
                      ),
                      if (_uploading)
                        Container(
                          width: 104,
                          height: 104,
                          decoration: const BoxDecoration(
                            color: Colors.black45,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.foreground,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.background,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.camera_alt_outlined,
                            size: 16,
                            color: context.background,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: busy ? null : _avatarMenu,
                  child: Text(
                    'Edit photo',
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _Label('Name'),
              TextFormField(
                controller: _fullname,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                decoration: const InputDecoration(hintText: 'Full name'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              _Label('Username'),
              TextFormField(
                controller: _username,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(30),
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                ],
                onChanged: _onUsernameChanged,
                decoration: InputDecoration(
                  hintText: 'username',
                  prefixText: '@',
                  suffixIcon: _availabilityIcon(context),
                  helperText: switch (_availability) {
                    _Availability.available => 'Available',
                    _ => null,
                  },
                  helperStyle: const TextStyle(color: AppColors.success),
                ),
                validator: (v) {
                  final error = validateUsername(v);
                  if (error != null) return error;
                  if (_availability == _Availability.taken) {
                    return 'That username is taken';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _Label('Bio'),
              TextFormField(
                controller: _bio,
                minLines: 3,
                maxLines: 6,
                maxLength: _bioMax,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'A few words about you',
                ),
                validator: (v) => (v ?? '').trim().length > _bioMax
                    ? 'At most $_bioMax characters'
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _availabilityIcon(BuildContext context) => switch (_availability) {
    _Availability.checking => const Padding(
      padding: EdgeInsets.all(14),
      child: SizedBox.square(
        dimension: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
    _Availability.available => const Icon(
      Icons.check_circle,
      color: AppColors.success,
      size: 20,
    ),
    _Availability.taken => const Icon(
      Icons.error_outline,
      color: AppColors.danger,
      size: 20,
    ),
    _ => null,
  };
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: context.muted,
      ),
    ),
  );
}
