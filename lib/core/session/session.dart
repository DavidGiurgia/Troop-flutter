import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/network/api_client.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/repositories/auth_repository.dart';
import 'package:zic_flutter/core/repositories/users_repository.dart';

/// The signed-in user, or null when signed out.
///
/// This is the single source of truth for authentication: the app shell
/// switches between the auth screens and the main tabs based on it.
class SessionController extends AsyncNotifier<Me?> {
  @override
  Future<Me?> build() async {
    final api = ref.watch(apiClientProvider);
    api.onSessionExpired = _onExpired;
    if (await api.tokens.read() == null) return null;
    try {
      return await ref.read(usersRepositoryProvider).me();
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.isNotFound) {
        await api.tokens.clear();
        return null;
      }
      rethrow; // e.g. offline: the shell shows a retry screen.
    }
  }

  Future<void> login(String identifier, String password) async {
    final me = await ref.read(authRepositoryProvider).login(identifier, password);
    state = AsyncData(me);
  }

  Future<void> register({
    required String fullname,
    required String username,
    required String email,
    required String password,
  }) async {
    final me = await ref
        .read(authRepositoryProvider)
        .register(
          fullname: fullname,
          username: username,
          email: email,
          password: password,
        );
    state = AsyncData(me);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  /// Re-reads the account (friend lists change after friend actions).
  Future<void> refreshMe() async {
    if (state.valueOrNull == null) return;
    try {
      state = AsyncData(await ref.read(usersRepositoryProvider).me());
    } catch (_) {
      // Keep the current value.
    }
  }

  void setMe(Me me) => state = AsyncData(me);

  void _onExpired() {
    if (state.valueOrNull != null) state = const AsyncData(null);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionController, Me?>(
  SessionController.new,
);

/// The current user (null when signed out or loading).
final meProvider = Provider<Me?>((ref) => ref.watch(sessionProvider).valueOrNull);

/// Changes only when a different user signs in or out. User-scoped state
/// watches this so it resets on logout.
final sessionUserIdProvider = Provider<String?>(
  (ref) => ref.watch(meProvider.select((me) => me?.id)),
);
