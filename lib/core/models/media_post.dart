import 'dart:io';

enum MediaType { image, video }

class MediaItem {
  final String url;
  final String publicId;
  final MediaType type;
  final int? width;
  final int? height;
  final double? duration;

  MediaItem({
    required this.url,
    required this.publicId,
    required this.type,
    this.width,
    this.height,
    this.duration,
  });

  factory MediaItem.fromJson(Map<String, dynamic> json) {
    return MediaItem(
      url: json['url'] as String? ?? '',
      publicId:
          json['publicId'] as String? ?? '', // Provide default empty string
      type: _parseMediaType(json['type']),
      width: json['width'] as int?,
      height: json['height'] as int?,
      duration: json['duration']?.toDouble(),
    );
  }

  static MediaType _parseMediaType(dynamic type) {
    if (type == null) return MediaType.image; // Default to image
    if (type is MediaType) return type;
    if (type is String) {
      return type.toLowerCase() == 'video' ? MediaType.video : MediaType.image;
    }
    return MediaType.image;
  }

  Map<String, dynamic> toJson() {
    return {
      'url': url,
      'publicId': publicId,
      'type': type.name, // Using enum extension
      'width': width,
      'height': height,
      'duration': duration,
    };
  }
}

class MediaPost {
  final String postId;
  final List<MediaItem> items;

  MediaPost({required this.postId, required this.items});

  factory MediaPost.fromJson(Map<String, dynamic> json) {
    return MediaPost(
      postId: json['postId'] as String? ?? '',
      items: _parseMediaItems(json['items']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'items': items.map((item) => item.toJson()).toList(),
    };
  }

  static List<MediaItem> _parseMediaItems(dynamic items) {
    if (items == null) return [];
    if (items is! List) return [];

    return items
        .map((item) {
          try {
            return MediaItem.fromJson(item);
          } catch (e) {
            print('Skipping invalid media item: $e');
            return MediaItem(url: '', publicId: '', type: MediaType.image);
          }
        })
        .where((item) => item.url.isNotEmpty)
        .toList();
  }
}

class MediaFile {
  final File? file;
  final String? url;
  final String? publicId;
  final MediaType type;
  final bool isNew;

  MediaFile({
    this.file,
    this.url,
    this.publicId,
    required this.type,
    this.isNew = false,
  });
}

class ResourceInfo {
  final String publicId;
  final String resourceType;
  final String format;
  final int width;
  final int height;
  final int bytes;
  final String secureUrl;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;

  ResourceInfo({
    required this.publicId,
    required this.resourceType,
    required this.format,
    required this.width,
    required this.height,
    required this.bytes,
    required this.secureUrl,
    required this.createdAt,
    this.metadata,
  });

  factory ResourceInfo.fromJson(Map<String, dynamic> json) {
    return ResourceInfo(
      publicId: json['public_id'],
      resourceType: json['resource_type'],
      format: json['format'],
      width: json['width'],
      height: json['height'],
      bytes: json['bytes'],
      secureUrl: json['secure_url'],
      createdAt: DateTime.parse(json['created_at']),
      metadata: json['image_metadata'],
    );
  }
}
