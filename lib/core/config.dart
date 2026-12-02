import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  AppConfig._();

  /// API origin, e.g. http://192.168.1.10:8000 (no trailing slash).
  static String get baseUrl {
    final url = dotenv.maybeGet('BASE_URL') ?? '';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }
}
