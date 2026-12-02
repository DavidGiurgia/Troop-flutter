import 'package:dio/dio.dart';

/// Every API failure surfaces as this, with a message fit for the UI.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isNetwork => statusCode == null;

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final response = error.response;
      if (response == null) {
        return const ApiException(
          'Cannot reach the server. Check your connection.',
        );
      }
      return ApiException(
        _messageFrom(response.data) ?? _fallback(response.statusCode),
        statusCode: response.statusCode,
      );
    }
    return ApiException('Something went wrong');
  }

  static String? _messageFrom(dynamic data) {
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) return message;
      if (message is List && message.isNotEmpty) {
        return message.first.toString();
      }
    }
    return null;
  }

  static String _fallback(int? status) {
    switch (status) {
      case 401:
        return 'Please sign in again';
      case 403:
        return "You don't have permission to do that";
      case 404:
        return 'Not found';
      case 429:
        return 'Too many attempts. Try again in a minute.';
      default:
        return 'Something went wrong';
    }
  }

  @override
  String toString() => message;
}

/// Short user-facing text for any error.
String errorMessage(Object? error) =>
    error == null ? 'Something went wrong' : ApiException.from(error).message;
