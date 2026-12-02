import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';

/// Round avatar with an initials fallback, or the masked placeholder used
/// for anonymous posts.
class Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  final bool anonymous;
  final VoidCallback? onTap;

  const Avatar({
    super.key,
    required this.url,
    required this.name,
    this.size = 40,
    this.anonymous = false,
    this.onTap,
  });

  const Avatar.anonymous({super.key, this.size = 40, this.onTap})
    : url = null,
      name = '',
      anonymous = true;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
      color: context.subtle,
      alignment: Alignment.center,
      child: anonymous
          ? Icon(Icons.masks_outlined, size: size * 0.5, color: context.muted)
          : Text(
              _initials,
              style: TextStyle(
                fontSize: size * 0.36,
                fontWeight: FontWeight.w600,
                color: context.muted,
              ),
            ),
    );

    final image = url == null || url!.isEmpty
        ? fallback()
        : CachedNetworkImage(
            imageUrl: url!,
            fit: BoxFit.cover,
            memCacheWidth: (size * 3).round(),
            placeholder: (_, _) => Container(color: context.subtle),
            errorWidget: (_, _, _) => fallback(),
          );

    final avatar = SizedBox.square(
      dimension: size,
      child: ClipOval(child: image),
    );
    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}
