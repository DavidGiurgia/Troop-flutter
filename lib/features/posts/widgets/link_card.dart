import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

Future<void> openUrl(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final ok =
      uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showToast(context, "Couldn't open the link");
}

/// Preview of a shared link (fetched server-side when the post was made).
class LinkCard extends StatelessWidget {
  final LinkInfo link;

  const LinkCard({super.key, required this.link});

  String get _host {
    final host = Uri.tryParse(link.url)?.host ?? link.url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  Widget build(BuildContext context) {
    final title = link.title?.trim();
    final description = link.description?.trim();
    final radius = BorderRadius.circular(12);

    return InkWell(
      borderRadius: radius,
      onTap: () => openUrl(context, link.url),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: context.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (link.imageUrl != null)
              AspectRatio(
                aspectRatio: 1.91,
                child: CachedNetworkImage(
                  imageUrl: link.imageUrl!,
                  fit: BoxFit.cover,
                  memCacheWidth: 1080,
                  placeholder: (_, _) => Container(color: context.subtle),
                  errorWidget: (_, _, _) => Container(color: context.subtle),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    link.siteName?.isNotEmpty == true ? link.siteName! : _host,
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                  if (title != null && title.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                  if (description != null && description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ],
                  if ((title == null || title.isEmpty) &&
                      (description == null || description.isEmpty))
                    Text(
                      link.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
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
