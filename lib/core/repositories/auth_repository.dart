import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/network/api_client.dart';
import 'package:zic_flutter/core/network/token_store.dart';

class AuthRepository {
  final ApiClient _api;

  AuthRepository(this._api);

  Future<Me> login(String identifier, String password) => _session(
    _api.post<Json>(
      '/auth/login',
      data: {'identifier': identifier, 'password': password},
      auth: false,
    ),
  );

  Future<Me> register({
    required String fullname,
    required String username,
    required String email,
    required String password,
  }) => _session(
    _api.post<Json>(
      '/auth/register',
      data: {
        'fullname': fullname,
        'username': username,
        'email': email,
        'password': password,
      },
      auth: false,
    ),
  );

  Future<Me> changePassword(String current, String next) => _session(
    _api.post<Json>(
      '/auth/change-password',
      data: {'currentPassword': current, 'newPassword': next},
    ),
  );

  /// `available` is false when taken or invalid.
  Future<bool> isUsernameAvailable(String username) async {
    final res = await _api.get<Json>(
      '/auth/username-available/${Uri.encodeComponent(username)}',
    );
    return res['available'] == true;
  }

  Future<void> logout() async {
    final tokens = await _api.tokens.read();
    await _api.tokens.clear();
    if (tokens != null) {
      try {
        await _api.post(
          '/auth/logout',
          data: {'refreshToken': tokens.refreshToken},
          auth: false,
        );
      } catch (_) {
        // Signing out locally is what matters.
      }
    }
  }

  Future<Me> _session(Future<Json> request) async {
    final res = await request;
    await _api.tokens.save(
      Tokens(res['accessToken'] as String, res['refreshToken'] as String),
    );
    return Me.fromJson(Json.from(res['user'] as Map));
  }
}

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);
