import 'package:flutter/material.dart';
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/core/models/complete_post.dart';
import 'package:zic_flutter/core/models/media_post.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/widgets/post_items/fullscreen_carousel.dart';
import 'package:zic_flutter/widgets/post_items/video_player_widget.dart';

class PostMedia extends StatefulWidget {
  final CompletePost post;

  const PostMedia({super.key, required this.post});

  @override
  State<PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<PostMedia> {
  void _openFullScreenCarousel(BuildContext context, int initialIndex) {
    if (widget.post.mediaPost?.items == null) return;
    final mediaItems = widget.post.mediaPost!.items;
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => FullscreenCarousel(
          mediaItems: mediaItems,
          initialIndex: initialIndex,
        ),
        transitionsBuilder: (context, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuad,
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.post.basePost.type != PostType.media ||
        widget.post.mediaPost == null ||
        widget.post.mediaPost!.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final mediaItems = widget.post.mediaPost!.items;
    final hasMultipleMedia = mediaItems.length > 1;
    final containsVideo = mediaItems.any(
      (item) => item.type == MediaType.video,
    );

   return Column(
      children: [
        const SizedBox(height: 8),
        if (containsVideo && !hasMultipleMedia)
          _buildVideoPlayer(mediaItems.first, context)
        else if (!hasMultipleMedia)
          _buildSingleImage(mediaItems.first, context)
        else
          _buildMediaGrid(mediaItems, context),
        const SizedBox(height: 8),
      ],
    );
  }
 Widget _buildVideoPlayer(MediaItem media, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: VideoPlayerWidget(
          videoUrl: media.url,
          thumbnailUrl: media.url, // or thumbnail
          autoPlay: true,
        ),
      ),
    );
  }

  Widget _buildSingleImage(MediaItem media, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: GestureDetector(
        onTap: () => _openFullScreenCarousel(context, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12.0),
          child: Hero(
            tag: 'media_${media.url}',
            child: CachedNetworkImage(
              imageUrl: media.url,
              fit: BoxFit.cover,
              placeholder: (context, url) => _buildPlaceholder(context),
              errorWidget: (context, url, error) => _buildErrorWidget(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGrid(List<MediaItem> mediaItems, BuildContext context) {
    final crossAxisCount = mediaItems.length == 2 ? 2 : 
                         mediaItems.length == 3 ? 2 : 
                         mediaItems.length >= 4 ? 2 : 1;
    final aspectRatio = mediaItems.length == 1 ? 16/9 :
                       mediaItems.length == 2 ? 1.5 :
                       mediaItems.length == 3 ? 1.3 : 1.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
          childAspectRatio: aspectRatio,
        ),
        itemCount: mediaItems.length > 4 ? 4 : mediaItems.length,
        itemBuilder: (context, index) {
          if (index == 3 && mediaItems.length > 4) {
            return _buildMoreItemsOverlay(mediaItems, index);
          }
          return _buildGridMediaItem(mediaItems[index], context, index);
        },
      ),
    );
  }

  Widget _buildGridMediaItem(MediaItem media, BuildContext context, int index) {
    return GestureDetector(
      onTap: () => _openFullScreenCarousel(context, index),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (media.type == MediaType.video)
            VideoPlayerWidget(
              videoUrl: media.url,
              thumbnailUrl: media.url,
              autoPlay: true,
              showControls: false,
            )
          else
            Hero(
              tag: 'media_${media.url}',
              child: CachedNetworkImage(
                imageUrl: media.url,
                fit: BoxFit.cover,
                placeholder: (context, url) => _buildPlaceholder(context),
                errorWidget: (context, url, error) => _buildErrorWidget(),
              ),
            ),
          if (media.type == MediaType.video)
            const Center(
              child: Icon(Icons.play_circle_fill, 
                size: 48, 
                color: Colors.white70,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMoreItemsOverlay(List<MediaItem> mediaItems, int index) {
    return GestureDetector(
      onTap: () => _openFullScreenCarousel(context, index),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: mediaItems[index].url,
            fit: BoxFit.cover,
            placeholder: (context, url) => _buildPlaceholder(context),
            errorWidget: (context, url, error) => _buildErrorWidget(),
          ),
          Container(
            color: Colors.black54,
            child: Center(
              child: Text(
                '+${mediaItems.length - 4}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    return Container(
      color: AppTheme.isDark(context) ? Colors.grey[800] : Colors.grey[200],
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      color: Colors.grey[200],
      child: const Center(
        child: Icon(Icons.broken_image, color: Colors.grey),
      ),
    );
  }
}