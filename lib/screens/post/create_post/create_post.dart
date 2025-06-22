import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/core/models/complete_post.dart';
import 'package:zic_flutter/core/providers/user_provider.dart';
import 'package:zic_flutter/screens/post/audience_selector.dart';
import 'package:zic_flutter/screens/post/create_post/action_buttons.dart';
import 'package:zic_flutter/screens/post/create_post/post_create_state.dart';
import 'package:zic_flutter/screens/post/create_post/post_input_area.dart';
import 'package:zic_flutter/widgets/button.dart';
import 'package:zic_flutter/widgets/post_items/post_item.dart';
import 'package:zic_flutter/widgets/switch.dart';

class CreatePost extends ConsumerStatefulWidget {
  // Revertit la ConsumerStatefulWidget
  final String initialAudience;
  final CompletePost? parentPost;
  final CompletePost? postToEdit;

  const CreatePost({
    super.key,
    this.initialAudience = "friends",
    this.postToEdit,
    this.parentPost,
  });

  @override
  ConsumerState<CreatePost> createState() => _CreatePostState();
}

class _CreatePostState extends ConsumerState<CreatePost> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Inițializează o singură dată!
    if (!_initialized) {
      ref
          .read(postCreationNotifierProvider.notifier)
          .initialize(
            postToEdit: widget.postToEdit,
            initialAudience: widget.initialAudience,
          );
      _initialized = true;
    }
  }

  @override
  void dispose() {
    // Cheamă disposeControllers pe notifier!
    ref.read(postCreationNotifierProvider.notifier).disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final postCreationState = ref.watch(postCreationNotifierProvider);
    final notifier = ref.read(postCreationNotifierProvider.notifier);

    final user = ref.read(userProvider).value;

    // Handle loading state for initial community fetch
    if (postCreationState.isLoading &&
        postCreationState.selectedCommunity == null &&
        widget.initialAudience != 'friends') {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text("Please login to create a post")),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.parentPost != null
              ? "Reply"
              : widget.postToEdit == null
              ? "New post"
              : "Edit post",
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: CustomButton(
              onPressed:
                  postCreationState.isValid && !postCreationState.isLoading
                      ? () async {
                        await notifier.submitPost(context: context);
                        if (!postCreationState.isLoading &&
                            postCreationState.isValid) {
                          if (context.mounted) Navigator.pop(context);
                        }
                      }
                      : () {},
              text:
                  widget.parentPost != null
                      ? "Reply"
                      : widget.postToEdit == null
                      ? "Post"
                      : "Update",
              bgColor:
                  postCreationState.isValid
                      ? AppTheme.foregroundColor(context)
                      : AppTheme.isDark(context)
                      ? AppTheme.grey800
                      : AppTheme.grey200,
              size: ButtonSize.small,
              isLoading: postCreationState.isLoading,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            margin: EdgeInsets.only(
              bottom: widget.parentPost != null ? 50.0 : 100.0,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((postCreationState.selectedCommunity != null &&
                              postCreationState
                                  .selectedCommunity!
                                  .allowAnonymousPosts) &&
                          postCreationState.selectedAudience != 'friends' ||
                      (widget.parentPost != null &&
                          widget.parentPost?.basePost.anonymousPost == true))
                    CustomSwitchTile(
                      title:
                          "${widget.parentPost != null ? "Reply" : "Post"} anonymously",
                      value: postCreationState.anonymousPost,
                      onChanged: (value) {
                        notifier.updateField('anonymousPost', value);
                      },
                      radius: 0,
                    ),

                  if (widget.parentPost != null)
                    PostItem(
                      post: widget.parentPost!,
                      actionButtons: false,
                      divider: false,
                    ),

                  PostInputArea(isReply: widget.parentPost != null),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Audience button
                if (widget.parentPost == null && widget.postToEdit == null)
                  AudienceSelector(),

                // Action buttons
                ActionButtons(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
