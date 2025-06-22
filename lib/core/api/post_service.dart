import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:zic_flutter/core/dto/create_post_dto.dart';
import 'package:zic_flutter/core/models/complete_post.dart';

class PostService {
  static String? baseUrl = dotenv.env['BASE_URL'];
  static const storage = FlutterSecureStorage();

  // Helper method for auth headers
  static Future<Map<String, String>> _authHeaders() async {
    final token = await storage.read(key: 'auth_token');
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Improved response handler
  static dynamic _handleResponse(http.Response response) {
    final responseBody = json.decode(utf8.decode(response.bodyBytes));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return responseBody['data'] ?? responseBody;
    } else {
      final errorMessage =
          responseBody['message'] ??
          responseBody['error'] ??
          'Request failed with status ${response.statusCode}';
      throw Exception(errorMessage);
    }
  }

  static List<CompletePost> _parsePostList(List<dynamic> responseData) {
    return responseData.map((json) {
      try {
        return CompletePost.fromJson(json);
      } catch (e, stackTrace) {
        print('Error parsing post item: $e');
        print('Stack trace: $stackTrace');
        print('Problematic item: $json');
        throw FormatException('Failed to parse post: ${e.toString()}');
      }
    }).toList();
  }

  // CREATE operations
  static Future<CompletePost> createPost(CreatePostDto createDto) async {
    final url = Uri.parse('$baseUrl/posts');
    try {
      final response = await http.post(
        url,
        headers: await _authHeaders(),
        body: json.encode(createDto.toJson()),
      );

      return CompletePost.fromJson(_handleResponse(response));
    } catch (e) {
      throw Exception('Failed to create post: ${e.toString()}');
    }
  }

  static Future<void> updatePost(String postId, UpdatePostDto updateDto) async {
    final url = Uri.parse('$baseUrl/posts/$postId');

    try {
      final response = await http.put(
        url,
        headers: await _authHeaders(),
        body: json.encode(updateDto.toJson()),
      );
      _handleResponse(response);
    } catch (e) {
      throw Exception('Failed to update post: ${e.toString()}');
    }
  }

  // READ operations
  static Future<CompletePost> getPostById(String id) async {
    final url = Uri.parse('$baseUrl/posts/$id');
    try {
      final response = await http.get(url, headers: await _authHeaders());
      return CompletePost.fromJson(_handleResponse(response));
    } catch (e) {
      throw Exception('Failed to load post: ${e.toString()}');
    }
  }

  static Future<List<CompletePost>> getFriendsFeed() async {
    final url = Uri.parse('$baseUrl/posts/friends-feed');

    try {
      final response = await http.get(url, headers: await _authHeaders());
      final responseData = _handleResponse(response) as List<dynamic>;

      return _parsePostList(responseData);
    } catch (e) {
      throw Exception('Failed to load feed: ${e.toString()}');
    }
  }

  static Future<List<CompletePost>> getCreatorPosts(String creatorId) async {
    final url = Uri.parse('$baseUrl/posts/creator/$creatorId');
    try {
      final response = await http.get(url, headers: await _authHeaders());
      final responseData = _handleResponse(response) as List<dynamic>;

      return _parsePostList(responseData);
    } catch (e) {
      throw Exception('Failed to load creator posts: ${e.toString()}');
    }
  }

  static Future<List<CompletePost>> getCommunityPosts(
    String communityId,
  ) async {
    final url = Uri.parse('$baseUrl/posts/community/$communityId');
    try {
      final response = await http.get(url, headers: await _authHeaders());
      final responseData = _handleResponse(response) as List<dynamic>;

      return _parsePostList(responseData);
    } catch (e) {
      throw Exception('Failed to load community posts: ${e.toString()}');
    }
  }

  static Future<List<CompletePost>> getPostReplies(String postId) async {
    final url = Uri.parse('$baseUrl/posts/$postId/replies');
    try {
      final response = await http.get(url, headers: await _authHeaders());
      final responseData = _handleResponse(response) as List<dynamic>;

      return responseData.map((json) {
        try {
          return CompletePost.fromJson(json);
        } catch (e) {
          throw FormatException('Failed to parse post: ${e.toString()}');
        }
      }).toList();
    } catch (e) {
      throw Exception('Failed to load replies: ${e.toString()}');
    }
  }

  static Future<CompletePost> revealIdentity(String postId) async {
    final url = Uri.parse('$baseUrl/posts/$postId/reveal');
    try {
      final response = await http.patch(url, headers: await _authHeaders());
      return CompletePost.fromJson(_handleResponse(response));
    } catch (e) {
      throw Exception('Failed to reveal identity: ${e.toString()}');
    }
  }

  // DELETE operation
  static Future<void> deletePost(String postId) async {
    final url = Uri.parse('$baseUrl/posts/$postId');
    try {
      final response = await http.delete(url, headers: await _authHeaders());
      _handleResponse(response);
    } catch (e) {
      throw Exception('Failed to delete post: ${e.toString()}');
    }
  }
}
