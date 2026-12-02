import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/auth/login_screen.dart';
import 'package:zic_flutter/features/home/main_shell.dart';
import 'package:zic_flutter/shared/navigation.dart';
import 'package:zic_flutter/shared/widgets/misc.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

class TroopApp extends ConsumerWidget {
  const TroopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Signing in or out swaps the root screen; drop any pushed routes too.
    ref.listen<String?>(sessionUserIdProvider, (previous, next) {
      if (previous != next) {
        navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });

    return MaterialApp(
      title: 'Troop',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    // Keep the current screen while a login/refresh is in flight.
    if (session.hasValue) {
      final Me? me = session.value;
      return me == null ? const LoginScreen() : const MainShell();
    }
    if (session.hasError) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            error: session.error,
            onRetry: () => ref.invalidate(sessionProvider),
          ),
        ),
      );
    }
    return const Scaffold(body: Center(child: TroopLogo(height: 40)));
  }
}
