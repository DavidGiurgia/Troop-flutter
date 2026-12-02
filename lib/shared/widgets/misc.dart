import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';

class TroopLogo extends StatelessWidget {
  final double height;

  const TroopLogo({super.key, this.height = 28});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    context.isDark
        ? 'lib/assets/images/Troop-white.svg'
        : 'lib/assets/images/Troop-black.svg',
    height: height,
  );
}

/// A user row: avatar, name, @username and an optional trailing action.
class UserTile extends StatelessWidget {
  final UserSummary user;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const UserTile({
    super.key,
    required this.user,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Avatar(url: user.avatarUrl, name: user.displayName, size: 44),
    title: Text(
      user.displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
    ),
    subtitle: Text(
      subtitle ?? '@${user.username}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.muted, fontSize: 13),
    ),
    trailing: trailing,
  );
}

/// Small uppercase section label.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
              color: context.muted,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Red count badge (unread chats, notifications).
class CountBadge extends StatelessWidget {
  final int count;
  final Widget child;

  const CountBadge({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: count > 0,
    backgroundColor: AppColors.accent,
    label: Text(count > 99 ? '99+' : '$count'),
    child: child,
  );
}
