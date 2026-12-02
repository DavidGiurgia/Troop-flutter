import 'package:flutter/material.dart';

/// Root navigator, so the shell can reset the stack on logout.
final navigatorKey = GlobalKey<NavigatorState>();

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

/// Opens a full-screen modal page (composer, editors).
Future<T?> pushModal<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(
      MaterialPageRoute(builder: (_) => screen, fullscreenDialog: true),
    );
