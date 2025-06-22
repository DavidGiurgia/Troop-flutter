import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mime/mime.dart';
import 'package:zic_flutter/core/models/media_post.dart';

class CloudinaryService {
  static final String? _baseUrl = dotenv.env['BASE_URL'];
  static const _storage = FlutterSecureStorage();

  static Future<Map<String, String>> _getAuthHeaders() async {
    final token = await _storage.read(key: 'auth_token');
    return {'Authorization': 'Bearer $token'};
  }

  static Future<List<MediaItem>> uploadMediaFiles({
    required List<File> files,
    String folder = 'posts',
  }) async {
    try {
      final url = Uri.parse('$_baseUrl/media/upload');
      final headers = await _getAuthHeaders();

      var request =
          http.MultipartRequest('POST', url)
            ..fields['folder'] = folder
            ..headers.addAll(headers);

      for (var file in files) {
        final mimeType =
            lookupMimeType(file.path) ?? 'application/octet-stream';
        final fileType = mimeType.split('/')[0];
        final fileExtension = mimeType.split('/')[1];

        request.files.add(
          await http.MultipartFile.fromPath(
            'files',
            file.path,
            contentType: http_parser.MediaType(fileType, fileExtension),
          ),
        );
      }

      final response = await request.send();
      final responseData = await http.Response.fromStream(response);
      return _handleListResponse(responseData, MediaItem.fromJson);
    } catch (e) {
      throw Exception('Failed to upload files: ${e.toString()}');
    }
  }

  static Future<void> deleteResources(List<String> publicIds) async {
    if (publicIds.isEmpty) return;

    try {
      final url = Uri.parse(
        '$_baseUrl/media/delete',
      ).replace(queryParameters: {'publicIds': publicIds.join(',')});

      final response = await http.delete(url, headers: await _getAuthHeaders());

      _handleResponse(response);
    } catch (e) {
      throw Exception('Failed to delete resources: ${e.toString()}');
    }
  }

  static Future<String> generateVideoThumbnail(String publicId) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/media/video-thumbnail/$publicId',
      ); // Use path parameter
      final response = await http.get(
        url,
        headers: await _getAuthHeaders(),
      ); // Change to GET

      final responseBody = _handleResponse(response);
      if (responseBody is Map<String, dynamic> &&
          responseBody.containsKey('thumbnailUrl')) {
        return responseBody['thumbnailUrl'] as String;
      } else {
        throw Exception('Invalid thumbnail response format');
      }
    } catch (e) {
      throw Exception('Failed to generate thumbnail: ${e.toString()}');
    }
  }

  static Future<ResourceInfo> getResourceInfo(String publicId) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/media/resource-info/$publicId',
      ); // Use path parameter
      final response = await http.get(
        url,
        headers: await _getAuthHeaders(),
      ); // Change to GET

      return ResourceInfo.fromJson(_handleResponse(response));
    } catch (e) {
      throw Exception('Failed to get resource info: ${e.toString()}');
    }
  }

  // Response handlers
  static dynamic _handleResponse(http.Response response) {
    final responseBody = json.decode(utf8.decode(response.bodyBytes));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return responseBody['data'] ?? responseBody;
    } else {
      final errorMessage =
          responseBody['message'] ??
          'Request failed with status ${response.statusCode}';
      throw Exception(errorMessage);
    }
  }

  static List<T> _handleListResponse<T>(
    http.Response response,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final responseData = _handleResponse(response);
    return (responseData as List).map((item) => fromJson(item)).toList();
  }
}
