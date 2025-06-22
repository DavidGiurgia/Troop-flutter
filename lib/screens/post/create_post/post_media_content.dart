import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/core/models/media_post.dart';
import 'package:zic_flutter/screens/post/create_post/post_create_state.dart';
import 'package:zic_flutter/screens/shared/custom_toast.dart';

class PostMediaContent extends ConsumerStatefulWidget {
  const PostMediaContent({super.key});

  @override
  ConsumerState<PostMediaContent> createState() => _PostMediaContentState();
}

class _PostMediaContentState extends ConsumerState<PostMediaContent> {
  final int _maxMediaAllowed = 4;
  //final int _maxVideoAllowed = 1; // Only allow 1 video per post
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pickMedia(context, ref);
    });
  }

  Future<void> _pickMedia(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(postCreationNotifierProvider.notifier);
    final currentMedia = ref.read(postCreationNotifierProvider).mediaFiles;
    final hasVideo = currentMedia.any((file) => file.type == MediaType.video);
    final mediaToPick = _maxMediaAllowed - currentMedia.length;

    if (mediaToPick <= 0) {
      if (context.mounted) {
        CustomToast.show(context, 'Maximum $_maxMediaAllowed files allowed.');
      }
      return;
    }

    try {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Photo Library'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.video_library),
                title: const Text('Video Library'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              if (!hasVideo)
                ListTile(
                  leading: const Icon(Icons.videocam),
                  title: const Text('Record Video'),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
            ],
          ),
        ),
      );

      if (source == null) return;

      List<XFile> pickedFiles = [];
      
      if (source == ImageSource.gallery) {
        // For gallery, let user pick multiple files
        pickedFiles = await _picker.pickMultiImage(
          imageQuality: 70,
          maxWidth: 1920,
          maxHeight: 1080,
        );
        
        // Allow video selection from gallery
        if (pickedFiles.isEmpty && !hasVideo) {
          final video = await _picker.pickVideo(source: ImageSource.gallery);
          if (video != null) pickedFiles.add(video);
        }
      } else {
        // For camera, capture single video
        if (!hasVideo) {
          final video = await _picker.pickVideo(source: ImageSource.camera);
          if (video != null) pickedFiles.add(video);
        }
      }

      if (pickedFiles.isNotEmpty) {
        // Convert to MediaFile objects
        final newMedia = pickedFiles.map((file) {
          final isVideo = file.path.toLowerCase().endsWith('.mp4') || 
                         file.path.toLowerCase().endsWith('.mov');
          return MediaFile(
            file: File(file.path),
            type: isVideo ? MediaType.video : MediaType.image,
            url: file.path,
            isNew: true,
          );
        }).toList();

        // Check video restrictions
        if (newMedia.any((file) => file.type == MediaType.video)) {
          if (hasVideo) {
            if (context.mounted) {
              CustomToast.show(context, 'You can only add one video per post');
            }
            return;
          }
          
          if (newMedia.length > 1) {
            if (context.mounted) {
              CustomToast.show(context, 'Cannot mix video with images');
            }
            return;
          }
        }

        // Enforce the limit
        final filesToAdd = newMedia.length > mediaToPick
            ? newMedia.sublist(0, mediaToPick)
            : newMedia;

        if (filesToAdd.length < newMedia.length && context.mounted) {
          CustomToast.show(
            context,
            'Only ${filesToAdd.length} files added. '
            'Maximum $_maxMediaAllowed reached.',
          );
        }

        notifier.addMediaFiles(filesToAdd);
      }
    } catch (e) {
      if (context.mounted) {
        CustomToast.show(context, 'Error selecting media: ${e.toString()}');
      }
    }
  }

  void _removeMedia(int index, WidgetRef ref) {
    ref.read(postCreationNotifierProvider.notifier).removeMediaFile(index);
  }

  void _removeAllMedia(WidgetRef ref) {
    final notifier = ref.read(postCreationNotifierProvider.notifier);
    notifier.updateField('mediaFiles', []);
    notifier.updateField('primaryMediaType', null);
  }

  @override
  Widget build(BuildContext context) {
    final mediaFiles = ref.watch(postCreationNotifierProvider).mediaFiles;
    final hasVideo = mediaFiles.any((file) => file.type == MediaType.video);

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 8),
          if (mediaFiles.isNotEmpty) ...[
            hasVideo 
                ? _buildVideoPlayer(context, ref, mediaFiles.first)
                : _buildImageGrid(context, ref, mediaFiles),
            if (mediaFiles.length < _maxMediaAllowed && !hasVideo)
              _buildAddMoreButton(context, ref),
          ] else
            _buildEmptyState(context, ref),
          if (mediaFiles.isEmpty) const SizedBox(height: 16.0),
          if (mediaFiles.isEmpty) _buildRemoveButton(ref),
        ],
      ),
    );
  }

  Widget _buildVideoPlayer(BuildContext context, WidgetRef ref, MediaFile video) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 50.0),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          children: [
            // Use a video player package like video_player here
            // VideoPlayer(video.file!),
            Container(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.play_circle_fill, 
                      size: 50, 
                      color: Colors.white70
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Video Preview',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: _buildRemoveIcon(0, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageGrid(BuildContext context, WidgetRef ref, List<MediaFile> mediaFiles) {
    return SizedBox(
      height: 250,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: mediaFiles.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return const SizedBox(width: 50);
          return _buildImageItem(context, ref, index - 1, mediaFiles[index - 1]);
        },
      ),
    );
  }

  Widget _buildImageItem(BuildContext context, WidgetRef ref, int index, MediaFile media) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 250,
            child: Stack(
              children: [
                Image.file(
                  media.file!,
                  fit: BoxFit.cover,
                  height: 250,
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: _buildRemoveIcon(index, ref),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddMoreButton(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(left: 50.0, top: 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Add more'),
          onPressed: () => _pickMedia(context, ref),
          style: TextButton.styleFrom(foregroundColor: Colors.grey),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(left: 50.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _pickMedia(context, ref),
        child: Container(
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppTheme.isDark(context) 
                  ? AppTheme.grey800 
                  : AppTheme.grey100,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.photo_library_rounded, size: 40, color: Colors.grey),
                SizedBox(height: 8),
                Text(
                  "Tap to add photos or video",
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRemoveButton(WidgetRef ref) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: () => _removeAllMedia(ref),
          child: const Text(
            "Remove media",
            style: TextStyle(color: Colors.grey, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildRemoveIcon(int index, WidgetRef ref) {
    return CircleAvatar(
      backgroundColor: Colors.black54,
      radius: 16,
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.close, color: Colors.white, size: 16),
        onPressed: () => _removeMedia(index, ref),
      ),
    );
  }
}