import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/config.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/network/token_store.dart';

/// HTTP client for the Troop API.
///
/// - Adds the access token to every request.
/// - On a 401, refreshes the session once (shared by concurrent requests)
///   and retries; if that fails, [onSessionExpired] fires.
/// - Converts every failure into an [ApiException].
class ApiClient {
  final Dio _dio;
  final TokenStore tokens;
  void Function()? onSessionExpired;
  Future<bool>? _refreshing;

  ApiClient(this.tokens, {String? baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl ?? AppConfig.baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          contentType: Headers.jsonContentType,
        ),
      ) {
    if (kDebugMode) _dio.interceptors.add(_DebugLog());
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokens.accessToken;
          if (token != null && options.extra['auth'] != false) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final options = error.requestOptions;
          final canRetry =
              error.response?.statusCode == 401 &&
              options.extra['auth'] != false &&
              options.extra['retried'] != true;
          if (!canRetry) return handler.next(error);

          if (await refreshSession()) {
            options.extra['retried'] = true;
            options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
            try {
              return handler.resolve(await _dio.fetch(options));
            } on DioException catch (e) {
              return handler.next(e);
            }
          }
          onSessionExpired?.call();
          handler.next(error);
        },
      ),
    );
  }

  /// Exchanges the refresh token for new tokens. Concurrent callers share one call.
  Future<bool> refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final current = await tokens.read();
    if (current == null) return false;
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': current.refreshToken},
        options: Options(extra: {'auth': false}),
      );
      final data = res.data!;
      await tokens.save(
        Tokens(data['accessToken'] as String, data['refreshToken'] as String),
      );
      return true;
    } on DioException catch (e) {
      // Only a real rejection ends the session; network errors keep it.
      if (e.response?.statusCode == 401) await tokens.clear();
      return false;
    }
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: _clean(query)));

  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    bool auth = true,
  }) => _send(
    () => _dio.post(
      path,
      data: data,
      queryParameters: _clean(query),
      options: Options(extra: {'auth': auth}),
    ),
  );

  Future<T> patch<T>(String path, {Object? data}) =>
      _send(() => _dio.patch(path, data: data));

  Future<T> put<T>(String path, {Object? data}) =>
      _send(() => _dio.put(path, data: data));

  Future<T> delete<T>(String path, {Object? data}) =>
      _send(() => _dio.delete(path, data: data));

  /// Multipart upload with progress (0..1).
  Future<T> upload<T>(
    String path,
    FormData form, {
    Map<String, dynamic>? query,
    void Function(double progress)? onProgress,
  }) => _send(
    () => _dio.post(
      path,
      data: form,
      queryParameters: _clean(query),
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 5),
        receiveTimeout: const Duration(minutes: 5),
      ),
      onSendProgress: (sent, total) {
        if (total > 0) onProgress?.call(sent / total);
      },
    ),
  );

  Future<T> _send<T>(Future<Response> Function() request) async {
    try {
      final res = await request();
      return res.data as T;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    return Map.of(query)..removeWhere((_, v) => v == null);
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(tokenStoreProvider)),
);

/// Debug builds print every API call to the console (`flutter run` output).
class _DebugLog extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('[api] -> ${options.method} ${options.uri}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final o = response.requestOptions;
    debugPrint('[api] <- ${response.statusCode} ${o.method} ${o.uri.path}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final o = err.requestOptions;
    final status = err.response?.statusCode;
    debugPrint(
      '[api] !! ${o.method} ${o.uri} failed: '
      '${status ?? err.type.name} ${err.response?.data ?? err.message ?? ''}',
    );
    handler.next(err);
  }
}
