import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/realtime/socket_service.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/chat/chat_providers.dart';
import 'package:zic_flutter/features/chat/chats_tab.dart';
import 'package:zic_flutter/features/communities/communities_tab.dart';
import 'package:zic_flutter/features/home/home_screen.dart';
import 'package:zic_flutter/features/posts/composer_screen.dart';
import 'package:zic_flutter/features/profile/profile_screen.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/avatar.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';

/// Bottom-tab shell for a signed-in user. Tabs keep their state.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;

  void _select(int index) {
    if (index == 2) {
      pushModal(context, const ComposerScreen());
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(socketServiceProvider); // keep the socket alive while signed in
    final me = ref.watch(meProvider);
    final chatUnread = ref.watch(chatUnreadCountProvider);
    if (me == null) return const SizedBox.shrink();

    final tabs = [
      const HomeScreen(),
      const CommunitiesTab(),
      const SizedBox.shrink(), // the "+" button opens the composer
      const ChatsTab(),
      ProfileScreen(userId: me.id),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.hairline, width: 0.5)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: context.background,
            indicatorColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
            height: 60,
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 26,
                color: states.contains(WidgetState.selected)
                    ? context.foreground
                    : context.muted,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups),
                label: 'Communities',
              ),
              NavigationDestination(
                icon: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.subtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.add, color: context.foreground),
                ),
                label: 'New post',
              ),
              NavigationDestination(
                icon: CountBadge(
                  count: chatUnread,
                  child: const Icon(Icons.chat_bubble_outline),
                ),
                selectedIcon: CountBadge(
                  count: chatUnread,
                  child: const Icon(Icons.chat_bubble),
                ),
                label: 'Chats',
              ),
              NavigationDestination(
                icon: Avatar(
                  url: me.avatarUrl,
                  name: me.displayName,
                  size: 28,
                ),
                selectedIcon: Container(
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: context.foreground, width: 1.5),
                  ),
                  child: Avatar(
                    url: me.avatarUrl,
                    name: me.displayName,
                    size: 26,
                  ),
                ),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
