import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/screens/post/create_post/post_create_state.dart';
import 'package:zic_flutter/screens/post/create_post/post_settings.dart';

class AudienceSelector extends ConsumerWidget {
  const AudienceSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postCreationState = ref.watch(postCreationNotifierProvider);

    return InkWell(
      onTap: () {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (context) => const PostSettingsBottomSheet(),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.backgroundColor(context),
          border: Border(
            top: BorderSide(
              color:
                  AppTheme.isDark(context)
                      ? AppTheme.grey800
                      : AppTheme.grey200,
              width: 1,
            ),
            bottom: BorderSide(
              color:
                  AppTheme.isDark(context)
                      ? AppTheme.grey800
                      : AppTheme.grey200,
              width: 1,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (postCreationState.selectedAudience != "friends")
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color:
                      AppTheme.isDark(context)
                          ? AppTheme.grey800
                          : AppTheme.grey100,
                  borderRadius: BorderRadius.circular(12), // Colțuri rotunjite
                  image:
                      postCreationState.selectedCommunity!.bannerUrl.isNotEmpty
                          ? DecorationImage(
                            image: NetworkImage(
                              postCreationState.selectedCommunity!.bannerUrl,
                            ),
                            fit: BoxFit.cover,
                          )
                          : null,
                ),
                child:
                    postCreationState.selectedCommunity!.bannerUrl.isEmpty
                        ? const Icon(TablerIcons.users_group, size: 24)
                        : null,
              ),

            if (postCreationState.selectedAudience == "friends")
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12), // Colțuri rotunjite
                ),
                child: const Icon(TablerIcons.users, size: 24),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    postCreationState.selectedAudience == "friends"
                        ? "Friends"
                        : postCreationState.selectedCommunity!.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    postCreationState.selectedAudience == "friends"
                        ? "Your friends will see this post"
                        : "${postCreationState.selectedCommunity!.members.length} members",
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
