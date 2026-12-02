import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';

/// Media attached to a post: one item at its own aspect ratio, several as a
/// swipeable carousel. Images open full screen; videos autoplay muted while
/// visible.
class PostMedia extends StatefulWidget {
  final List<MediaItem> media;

  const PostMedia({super.key, required this.media});

  @override
  State<PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<PostMedia> {
  int _page = 0;

  double get _aspectRatio {
    final ratio = widget.media.first.aspectRatio ?? 1;
    // Between 4:5 portrait and 1.91:1 landscape, like most feeds.
    return ratio.clamp(0.8, 1.91);
  }

  void _openViewer(int index) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, _, _) =>
            MediaViewer(media: widget.media, initialIndex: index),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    if (media.isEmpty) return const SizedBox.shrink();

    Widget tile(int i) => GestureDetector(
      onTap: media[i].isVideo ? null : () => _openViewer(i),
      child: media[i].isVideo
          ? PostVideo(item: media[i], onExpand: () => _openViewer(i))
          : CachedNetworkImage(
              imageUrl: media[i].url,
              fit: BoxFit.cover,
              memCacheWidth: 1080,
              placeholder: (_, _) => Container(color: context.subtle),
              errorWidget: (_, _, _) => Container(
                color: context.subtle,
                child: Icon(Icons.broken_image_outlined, color: context.muted),
              ),
            ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: _aspectRatio,
        child: media.length == 1
            ? tile(0)
            : Stack(
                children: [
                  PageView.builder(
                    itemCount: media.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => tile(i),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_page + 1}/${media.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Inline video: plays muted while mostly visible, pauses otherwise.
class PostVideo extends StatefulWidget {
  final MediaItem item;
  final VoidCallback? onExpand;
  final bool autoplay;

  const PostVideo({
    super.key,
    required this.item,
    this.onExpand,
    this.autoplay = true,
  });

  @override
  State<PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? _controller;
  bool _muted = true;
  bool _visible = false;
  bool _failed = false;

  Future<void> _ensureController() async {
    if (_controller != null || _failed) return;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.item.url),
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_muted ? 0 : 1);
      if (!mounted) return;
      setState(() {});
      if (_visible && widget.autoplay) controller.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onVisibility(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction > 0.6;
    if (_visible) {
      _ensureController().then((_) {
        final c = _controller;
        if (c != null && c.value.isInitialized && widget.autoplay) c.play();
      });
    } else {
      _controller?.pause();
    }
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _controller?.setVolume(_muted ? 0 : 1);
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      _ensureController();
      return;
    }
    setState(() => c.value.isPlaying ? c.pause() : c.play());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    final thumb = widget.item.thumbnailUrl;

    return VisibilityDetector(
      key: ValueKey('video-${widget.item.publicId}-${identityHashCode(this)}'),
      onVisibilityChanged: _onVisibility,
      child: GestureDetector(
        onTap: _togglePlay,
        onDoubleTap: widget.onExpand,
        child: Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: c.value.size.width,
                    height: c.value.size.height,
                    child: VideoPlayer(c),
                  ),
                )
              else if (thumb != null)
                CachedNetworkImage(imageUrl: thumb, fit: BoxFit.cover),
              if (_failed)
                const Center(
                  child: Icon(Icons.error_outline, color: Colors.white70),
                )
              else if (!ready || !c.value.isPlaying)
                const Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    size: 52,
                    color: Colors.white70,
                  ),
                ),
              Positioned(
                right: 8,
                bottom: 8,
                child: _RoundIcon(
                  icon: _muted ? Icons.volume_off : Icons.volume_up,
                  onTap: _toggleMute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundIcon({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        color: Colors.black54,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );
}

/// Full-screen, swipeable, zoomable media viewer.
class MediaViewer extends StatefulWidget {
  final List<MediaItem> media;
  final int initialIndex;

  const MediaViewer({super.key, required this.media, this.initialIndex = 0});

  @override
  State<MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<MediaViewer> {
  late final _controller = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            pageController: _controller,
            itemCount: widget.media.length,
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            builder: (context, i) {
              final item = widget.media[i];
              if (item.isVideo) {
                return PhotoViewGalleryPageOptions.customChild(
                  disableGestures: true,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: item.aspectRatio ?? 16 / 9,
                      child: PostVideo(item: item),
                    ),
                  ),
                );
              }
              return PhotoViewGalleryPageOptions(
                imageProvider: CachedNetworkImageProvider(item.url),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 3,
                heroAttributes: PhotoViewHeroAttributes(tag: item.url),
              );
            },
          ),
          SafeArea(
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}
