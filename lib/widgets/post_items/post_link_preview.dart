import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_link_previewer/flutter_link_previewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' show PreviewData;
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/core/models/complete_post.dart';
import 'package:zic_flutter/core/models/link.dart';
import 'package:zic_flutter/screens/shared/custom_toast.dart';

class PostLinkPreview extends StatefulWidget {
  final CompletePost post;

  const PostLinkPreview({super.key, required this.post});

  @override
  State<PostLinkPreview> createState() => _PostLinkPreviewState();
}

class _PostLinkPreviewState extends State<PostLinkPreview> {
  PreviewData? _previewData;
  bool _isValidUrl = true;

  @override
  Widget build(BuildContext context) {
    if (widget.post is! LinkPost) {
      return const SizedBox.shrink();
    }

    final linkPost = widget.post as LinkPost;
    final url = _ensureValidUrl(linkPost.url);

    if (url == null || !_isValidUrl) {
      return _buildInvalidUrlWidget(context, linkPost.url);
    }

    return _buildLinkPreview(context, url);
  }

  Widget _buildLinkPreview(BuildContext context, String url) {
    final style = TextStyle(
      color: AppTheme.foregroundColor(context),
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.375,
    );

    return Column(
      children: [
        InkWell(
          onTap: () => _launchURL(context, url),
          borderRadius: BorderRadius.circular(14.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.0),
              // color:
              //     AppTheme.isDark(context)
              //         ? AppTheme.grey900
              //         : AppTheme.grey100,
              border: Border.all(
                color:
                    AppTheme.foregroundColor(context).withOpacity(0.1),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14.0),
              child: LinkPreview(
                enableAnimation: true,
                text: url,
                width: MediaQuery.of(context).size.width,
                onLinkPressed: (url) => _launchURL(context, url),
                openOnPreviewTitleTap: true,
                openOnPreviewImageTap: true,
                linkStyle: style,
                metadataTextStyle: style.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                metadataTitleStyle: style.copyWith(fontWeight: FontWeight.w800),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                textStyle: style,
                previewData: _previewData,
                onPreviewDataFetched: (data) {
                  setState(() {
                    _previewData = data;
                  });
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInvalidUrlWidget(BuildContext context, String invalidUrl) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppTheme.isDark(context) ? AppTheme.grey900 : AppTheme.grey100,
      ),
      child: Row(
        children: [
          const Icon(Icons.link_off, color: Colors.red),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Invalid URL: $invalidUrl host: ${Uri.tryParse(invalidUrl)?.host ?? invalidUrl}',
              style: TextStyle(color: AppTheme.foregroundColor(context)),
            ),
          ),
        ],
      ),
    );
  }

  String? _ensureValidUrl(String url) {
    if (url.isEmpty) return null;

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAbsolutePath) return null;

    return url;
  }

  Future<void> _launchURL(BuildContext context, String url) async {
    final validUrl = _ensureValidUrl(url);
    if (validUrl == null) {
      setState(() => _isValidUrl = false);
      return;
    }

    final uri = Uri.parse(validUrl);
    try {
      if (!await canLaunchUrl(uri)) {
        _showUrlDetails(context, url);
        return;
      }

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );

      if (!launched) {
        _showUrlDetails(context, url);
      }
    } catch (e) {
      CustomToast.show(
        context,
        'Could not open link',
        duration: const Duration(seconds: 2),
      );
      debugPrint('URL Launch Error: $e');
    }
  }

  void _showUrlDetails(BuildContext context, String url) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Link Details'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'URL failed to launch. You can copy it manually:',
                  style: TextStyle(
                    color: Colors.red.withOpacity(0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(url),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (context.mounted) {
                    CustomToast.show(context, 'Link copied to clipboard');
                    Navigator.pop(context);
                  }
                },
                child: const Text('Copy'),
              ),
            ],
          ),
    );
  }
}
