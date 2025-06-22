import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:validators/validators.dart';
import 'package:zic_flutter/core/api/community_service.dart';
import 'package:zic_flutter/core/api/post_service.dart';
import 'package:zic_flutter/core/dto/create_post_dto.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/models/complete_post.dart';
import 'package:zic_flutter/core/models/media_post.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/providers/user_provider.dart';
import 'package:zic_flutter/screens/post/create_post/post_create_state.dart'; // Importă noua stare
import 'package:zic_flutter/screens/shared/custom_toast.dart';

class PostCreationNotifier extends StateNotifier<PostCreationState> {
  final Ref _ref;

  PostCreationNotifier(this._ref) : super(PostCreationState.initial());

  /// Cheamă asta la initState din widget!
  void initialize({
    CompletePost? postToEdit,
    String initialAudience = "friends",
  }) async {
    // Resetează complet starea și dispune tot
    _disposeControllers();
    state = PostCreationState.initial();

    if (postToEdit != null) {
      await _setFromExistingPost(postToEdit, initialAudience);
    } else {
      state = state.copyWith(
        selectedAudience: initialAudience,
        anonymousPost: false,
      );
      if (initialAudience != "friends") {
        fetchCommunityDetails(initialAudience);
      }
    }
  }

  Future<void> _setFromExistingPost(CompletePost post, String audience) async {
    final textController = TextEditingController(text: post.basePost.caption);
    final focusNode = FocusNode();
    TextEditingController urlController = TextEditingController();
    List<TextEditingController> optionControllers = [];
    List<MediaFile> mediaFiles = [];

    // Prelucrare în funcție de tipul postării
    switch (post.basePost.type) {
      case PostType.text:
        break;

      case PostType.link:
        if (post.linkPost != null) {
          urlController.text = post.linkPost!.url;
        }
        break;

      case PostType.poll:
        if (post.pollPost != null) {
          optionControllers =
              post.pollPost!.options
                  .map((o) => TextEditingController(text: o.text))
                  .toList();
        }
        // Asigură-te că avem minim 2 opțiuni
        while (optionControllers.length < 2) {
          optionControllers.add(TextEditingController());
        }
        break;

      case PostType.media:
        if (post.mediaPost != null) {
          mediaFiles =
              post.mediaPost!.items
                  .map(
                    (item) => MediaFile(
                      url: item.url,
                      publicId: item.publicId,
                      type:
                          item.type == 'video'
                              ? MediaType.video
                              : MediaType.image,
                      isNew: false, // Existing files aren't new
                    ),
                  )
                  .toList();
        }
        break;
    }

    state = state.copyWith(
      textController: textController,
      textFocusNode: focusNode,
      urlController: urlController,
      optionControllers:
          optionControllers.isNotEmpty
              ? optionControllers
              : [TextEditingController(), TextEditingController()],
      mediaFiles: mediaFiles,
      selectedPostType: post.basePost.type.name,
      selectedAudience: post.basePost.communityId ?? audience,
      anonymousPost: post.basePost.anonymousPost,
      editingPostId: post.basePost.id,
      parentPost: post,
      primaryMediaType:
          post.basePost.type == PostType.media
              ? (post.mediaPost?.items.any((i) => i.type == 'video') ?? false)
                  ? MediaType.video
                  : MediaType.image
              : null,
    );

    if (post.basePost.communityId != null) {
      await fetchCommunityDetails(post.basePost.communityId!);
    }
  }

  void requestTextFocus() {
    // Asigură-te că widget-ul este încă montat
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (state.textFocusNode.hasFocus) return;
      state.textFocusNode.requestFocus();
    });
  }

  void updateField(String fieldName, dynamic value) {
    switch (fieldName) {
      case 'text':
        state.textController.text = value as String;
        break;
      case 'url':
        state.urlController.text = value as String;
        break;
      case 'selectedPostType':
        updatePostType(value as String);
        return;
      case 'selectedAudience':
        state = state.copyWith(selectedAudience: value);
        break;
      case 'anonymousPost':
        state = state.copyWith(anonymousPost: value);
        break;
      case 'selectedCommunity':
        state = state.copyWith(selectedCommunity: value);
        break;
      case 'isLoading':
        state = state.copyWith(isLoading: value);
        break;
      case 'isValid':
        state = state.copyWith(isValid: value);
        break;
      case 'validationMessage':
        state = state.copyWith(validationMessage: value);
        break;
      default:
        debugPrint('Unknown field: $fieldName');
    }
    validatePost();
  }

  // In PostCreationNotifier
  void selectCommunityAudience(Community community) {
    state = state.copyWith(
      selectedAudience: community.id,
      selectedCommunity: community,
      anonymousPost: false,
    );
    validatePost();
  }

  void selectFriendsAudience() {
    state = state.copyWith(
      selectedAudience: 'friends',
      selectedCommunity: null,
      anonymousPost: false,
    );
    validatePost();
  }

  void updatePostType(String newType) {
    // Dispose controllers/clear lists for old content before switching type
    if (state.selectedPostType == 'poll') {
      for (var controller in state.optionControllers) {
        controller.dispose();
      }
    } else if (state.selectedPostType == 'link') {
      state.urlController.dispose(); // Dispose the old URL controller
    }

    state = state.copyWith(
      selectedPostType: newType,
      urlController: TextEditingController(),
      optionControllers: [],
      mediaFiles: [],
      isValid: false, // Reset validity
      validationMessage: null, // Clear validation messages on type change
    );
    validatePost(); // Re-validate after type change
  }

  /// Adds a new poll option. Ensures immutability and adds a new controller.
  void addPollOption() {
    if (state.optionControllers.length >= 4) {
      return;
    }
    // Create a NEW list with existing controllers + the new one
    final newControllers = List<TextEditingController>.from(
      state.optionControllers,
    )..add(TextEditingController());
    state = state.copyWith(optionControllers: newControllers);
    validatePost();
  }

  /// Removes a poll option at the given index. Disposes the removed controller.
  void removePollOption(int index) {
    if (state.optionControllers.length <= 2) {
      return;
    }
    if (index >= 0 && index < state.optionControllers.length) {
      // Dispose the controller being removed to prevent memory leaks
      final removedController = state.optionControllers[index];
      removedController.dispose();

      // Create a NEW list by removing the item
      final newControllers = List<TextEditingController>.from(
        state.optionControllers,
      )..removeAt(index);
      state = state.copyWith(optionControllers: newControllers);
      validatePost();
    }
  }

  // Add support for both images and videos
  void addMediaFiles(List<MediaFile> files) {
    if (state.mediaFiles.length + files.length > 10) {
      return;
    }

    state = state.copyWith(
      mediaFiles: [...state.mediaFiles, ...files],
      primaryMediaType:
          files.any((f) => f.type == MediaType.video) ||
                  state.primaryMediaType == MediaType.video
              ? MediaType.video
              : MediaType.image,
    );

    validatePost();
  }

  void removeMediaFile(int index) {
    if (index >= 0 && index < state.mediaFiles.length) {
      final updatedFiles = List<MediaFile>.from(state.mediaFiles)
        ..removeAt(index);
      state = state.copyWith(
        mediaFiles: updatedFiles,
        primaryMediaType:
            updatedFiles.any((f) => f.type == MediaType.video)
                ? MediaType.video
                : MediaType.image,
      );
      validatePost();
    }
  }

  Future<void> fetchCommunityDetails(String communityId) async {
    state = state.copyWith(isLoading: true, validationMessage: null);
    try {
      final community = await CommunityService.getCommunityById(communityId);
      state = state.copyWith(
        selectedCommunity: community,
        selectedAudience: communityId, // Set audience to community ID
        isLoading: false,
        validationMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        validationMessage: 'Failed to load community details.',
        isValid: false,
        isLoading: false,
      );
    }
  }

  void validatePost() {
    String? message;
    bool currentIsValid = true;

    if (state.selectedAudience == 'friends' && state.anonymousPost) {
      message = "You cannot post anonymously to your friends.";
      currentIsValid = false;
    } else {
      switch (state.selectedPostType) {
        case 'text':
          currentIsValid = state.textController.text.trim().isNotEmpty;
          message = currentIsValid ? null : "Post content is required.";
          break;
        case 'link':
          if (state.urlController.text.trim().isEmpty) {
            message = "URL is required.";
            currentIsValid = false;
          } else if (!isURL(state.urlController.text)) {
            message = "Please enter a valid URL.";
            currentIsValid = false;
          }
          break;
        case 'poll':
          if (state.textController.text.trim().isEmpty) {
            message = "Poll question is required.";
            currentIsValid = false;
          } else if (state.optionControllers.length < 2) {
            message = "At least two poll options are required.";
            currentIsValid = false;
          } else if (state.optionControllers.any(
            (controller) => controller.text.trim().isEmpty,
          )) {
            message = "All poll options must be filled.";
            currentIsValid = false;
          }
          break;
        case 'media':
          if (state.mediaFiles.isEmpty) {
            message = "Please select at least one media file.";
            currentIsValid = false;
          } else if (state.primaryMediaType == MediaType.video &&
              state.mediaFiles.length > 1) {
            message = "You can only upload one video at a time.";
            currentIsValid = false;
          }
          break;
        default:
          message = null;
          currentIsValid = true;
      }
    }

    if (currentIsValid != state.isValid || message != state.validationMessage) {
      state = state.copyWith(
        isValid: currentIsValid,
        validationMessage: message,
      );
    }
  }

  void updateText(String newText) {
    final textController = state.textController;
    final previousSelection = textController.selection;

    textController.text = newText;

    // Păstrează poziția cursorului dacă este validă
    if (previousSelection.start <= newText.length) {
      textController.selection = previousSelection;
    } else {
      textController.selection = TextSelection.collapsed(
        offset: newText.length,
      );
    }

    validatePost();
  }

  Future<void> submitPost({required BuildContext context}) async {
    if (!state.isValid) {
      CustomToast.show(context, state.validationMessage ?? 'Invalid post data');
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      if (state.editingPostId != null) {
        await _updateExistingPost(context);
      } else {
        await _createNewPost(context);
      }

      resetPostData();
      CustomToast.show(
        context,
        'Post successfully ${state.editingPostId != null ? 'updated' : 'created'}',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        validationMessage: 'Error: ${e.toString()}',
      );
      CustomToast.show(
        context,
        'Failed to ${state.editingPostId != null ? 'update' : 'create'} post',
      );
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _createNewPost(BuildContext context) async {
    final createDto = CreatePostDto(
      authorId: _ref.read(userProvider).value!.id,
      type: PostType.values.firstWhere(
        (e) => e.name == state.selectedPostType,
        orElse: () => PostType.text,
      ),
      caption: state.textController.text.trim(),
      parentId: state.parentPost?.basePost.id,
      rootId: state.editingPostId,
      communityId:
          state.selectedAudience != 'friends' ? state.selectedAudience : null,
      anonymousPost: state.anonymousPost,
      specificData: _getSpecificData(),
    );

    await PostService.createPost(createDto);
  }

  Future<void> _updateExistingPost(BuildContext context) async {
    final updateDto = UpdatePostDto(
      caption: state.textController.text.trim(),
      anonymousPost: state.anonymousPost,
      specificData: _getSpecificData(),
    );

    await PostService.updatePost(state.editingPostId!, updateDto);
  }

  dynamic _getSpecificData() {
    switch (state.selectedPostType) {
      case 'media':
        // For new posts, return files to upload
        if (state.editingPostId == null) {
          return state.mediaFiles
              .where((file) => file.isNew)
              .map((file) => file.file!.path)
              .toList();
        }
        // For editing posts, return the full media list
        return state.mediaFiles
            .map(
              (file) => {
                if (file.isNew)
                  {
                    // New file to upload
                    'file': file.file!.path,
                    'type': file.type.name,
                  }
                else
                  {
                    // Existing file
                    'url': file.url,
                    'publicId': file.publicId,
                    'type': file.type.name,
                  },
              },
            )
            .toList();

      case 'poll':
        return state.optionControllers
            .where((c) => c.text.trim().isNotEmpty)
            .map((c) => c.text.trim())
            .toList();

      case 'link':
        return state.urlController.text.trim();

      default:
        return null;
    }
  }

  void resetPostData() {
    // Dispune toate resursele existente
    state.dispose();

    // Creează o stare complet nouă
    state = PostCreationState(
      textController: TextEditingController(),
      textFocusNode: FocusNode(),
      urlController: TextEditingController(),
      optionControllers: [TextEditingController(), TextEditingController()],
      mediaFiles: [],
      selectedPostType: 'text',
      selectedAudience: 'friends',
      anonymousPost: false,
      isLoading: false,
      validationMessage: null,
      isValid: false,
      selectedCommunity: null,
    );
  }

  /// Cheamă asta la dispose din widget!
  void disposeControllers() => _disposeControllers();

  void _disposeControllers() {
    state.textController.dispose();
    state.textFocusNode.dispose();
    state.urlController.dispose();
    for (var c in state.optionControllers) {
      c.dispose();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }
}
