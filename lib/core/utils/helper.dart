// import 'dart:io';

// import 'package:flutter/foundation.dart';
// import 'package:zic_flutter/core/models/media_post.dart';

// Future<List<File>> _getMediaFilesFromItems(List<MediaItem> items) async {
//   final List<File> files = [];
  
//   for (final item in items) {
//     try {
//       // Presupunem că avem un serviciu care poate descărca fișiere temporare
//       final file = await MediaDownloadService.downloadToFile(item.url);
//       files.add(file);
//     } catch (e) {
//       debugPrint('Failed to get file for ${item.publicId}: $e');
//     }
//   }
  
//   return files;
// }