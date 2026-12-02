import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import 'package:zic_flutter/core/models/json.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/network/api_client.dart';

enum UploadKind { posts, avatars, banners }

class MediaRepository {
  final ApiClient _api;

  MediaRepository(this._api);

  /// Uploads picked files to Cloudinary (through the API) and returns the
  /// items to attach to a post, avatar or banner.
  Future<List<MediaItem>> upload(
    List<XFile> files, {
    UploadKind kind = UploadKind.posts,
    void Function(double progress)? onProgress,
  }) async {
    final form = FormData();
    for (final file in files) {
      final mime =
          file.mimeType ?? lookupMimeType(file.name) ?? 'application/octet-stream';
      form.files.add(
        MapEntry(
          'files',
          MultipartFile.fromBytes(
            await file.readAsBytes(),
            filename: file.name,
            contentType: MediaType.parse(mime),
          ),
        ),
      );
    }
    final res = await _api.upload<List<dynamic>>(
      '/media/upload',
      form,
      query: {'kind': kind.name},
      onProgress: onProgress,
    );
    return parseList(res, MediaItem.fromJson);
  }

  /// Cleans up uploads that were never attached to anything.
  Future<void> discard(List<MediaItem> items) async {
    if (items.isEmpty) return;
    try {
      await _api.delete(
        '/media',
        data: {
          'items': [
            for (final i in items) {'publicId': i.publicId, 'type': i.type.name},
          ],
        },
      );
    } catch (_) {
      // Best effort.
    }
  }
}

final mediaRepositoryProvider = Provider(
  (ref) => MediaRepository(ref.watch(apiClientProvider)),
);
