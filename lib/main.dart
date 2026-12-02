import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/app.dart';
import 'package:zic_flutter/core/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? problem;
  try {
    await dotenv.load(fileName: '.env');
    if (AppConfig.baseUrl.isEmpty) problem = 'BASE_URL is missing from .env';
  } catch (e) {
    problem = 'Could not load .env: $e';
  }
  debugPrint('[app] API: ${AppConfig.baseUrl} (${kReleaseMode ? 'release' : 'debug'})');

  if (problem != null) {
    debugPrint('[app] $problem');
    runApp(_ConfigError(problem));
    return;
  }
  runApp(const ProviderScope(child: TroopApp()));
}

/// Shown instead of the app when it cannot know where the API is.
class _ConfigError extends StatelessWidget {
  final String message;

  const _ConfigError(this.message);

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '$message\n\nAdd BASE_URL=http://<your-pc-ip>:8000 to .env and restart.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
