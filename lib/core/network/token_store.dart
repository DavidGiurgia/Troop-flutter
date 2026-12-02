import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  final String accessToken;
  final String refreshToken;

  const Tokens(this.accessToken, this.refreshToken);
}

/// Keeps the session tokens in secure storage, cached in memory.
class TokenStore {
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  final FlutterSecureStorage _storage;
  Tokens? _cache;
  bool _loaded = false;

  TokenStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  Future<Tokens?> read() async {
    if (_loaded) return _cache;
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    _cache = access != null && refresh != null ? Tokens(access, refresh) : null;
    _loaded = true;
    return _cache;
  }

  String? get accessToken => _cache?.accessToken;

  Future<void> save(Tokens tokens) async {
    _cache = tokens;
    _loaded = true;
    await _storage.write(key: _accessKey, value: tokens.accessToken);
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
  }

  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
