import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/profile/edit_profile_screen.dart';
import 'package:zic_flutter/features/settings/blocked_users_screen.dart';
import 'package:zic_flutter/features/settings/change_password_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final mode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const SectionLabel('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: context.foreground,
                selectedForegroundColor: context.background,
                side: BorderSide(color: context.hairline),
              ),
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (s) =>
                  ref.read(themeModeProvider.notifier).set(s.first),
            ),
          ),
          const SectionLabel('Account'),
          if (me != null)
            ListTile(
              leading: const Icon(Icons.alternate_email),
              title: Text('@${me.username}'),
              subtitle: Text(
                me.email,
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
            ),
          _Tile(
            icon: Icons.edit_outlined,
            label: 'Edit profile',
            onTap: () => pushModal(context, const EditProfileScreen()),
          ),
          _Tile(
            icon: Icons.lock_outline,
            label: 'Change password',
            onTap: () => push(context, const ChangePasswordScreen()),
          ),
          _Tile(
            icon: Icons.block,
            label: 'Blocked users',
            onTap: () => push(context, const BlockedUsersScreen()),
          ),
          const Divider(height: 24),
          _Tile(
            icon: Icons.logout,
            label: 'Log out',
            chevron: false,
            onTap: () => _logout(context, ref),
          ),
          _Tile(
            icon: Icons.delete_forever_outlined,
            label: 'Delete account',
            destructive: true,
            chevron: false,
            onTap: () => _deleteAccount(context, ref),
          ),
          const SizedBox(height: 32),
          Center(
            child: Column(
              children: [
                const TroopLogo(height: 20),
                const SizedBox(height: 6),
                Text(
                  'Troop',
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Log out?',
      confirmLabel: 'Log out',
    );
    if (!ok) return;
    if (!context.mounted) return;
    await runGuarded(context, ref.read(sessionProvider.notifier).logout);
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final me = ref.read(meProvider);
    if (me == null) return;
    final first = await confirm(
      context,
      title: 'Delete your account?',
      message:
          'Your profile, posts, friendships and messages will be permanently '
          'deleted. This cannot be undone.',
      confirmLabel: 'Continue',
      destructive: true,
    );
    if (!first || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _TypeToConfirmDialog(username: me.username),
    );
    if (confirmed != true || !context.mounted) return;

    // Read everything needed before the account (and this screen) goes away.
    final users = ref.read(usersRepositoryProvider);
    final session = ref.read(sessionProvider.notifier);
    final ok = await runGuarded(context, users.deleteAccount);
    if (!ok) return;
    try {
      await session.logout();
    } catch (_) {
      // The account is gone either way.
    }
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool chevron;

  const _Tile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.danger : null;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      trailing: chevron
          ? Icon(Icons.chevron_right, color: context.muted)
          : null,
      onTap: onTap,
    );
  }
}

class _TypeToConfirmDialog extends StatefulWidget {
  final String username;

  const _TypeToConfirmDialog({required this.username});

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _matches =>
      _controller.text.trim().toLowerCase() == widget.username.toLowerCase();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(
      'Confirm deletion',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Type '),
              TextSpan(
                text: widget.username,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const TextSpan(text: ' to confirm.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          autofocus: true,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: widget.username),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text('Cancel', style: TextStyle(color: context.muted)),
      ),
      TextButton(
        onPressed: _matches ? () => Navigator.pop(context, true) : null,
        child: Text(
          'Delete account',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: _matches
                ? AppColors.danger
                : AppColors.danger.withValues(alpha: 0.4),
          ),
        ),
      ),
    ],
  );
}
