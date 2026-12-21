import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/media_item.dart';
import 'platform_bridge.dart';

/// Satu galeri untuk Foto + Video hasil rekaman RecordDay.
class MediaLibrary extends ChangeNotifier {
  MediaLibrary._();

  static final MediaLibrary instance = MediaLibrary._();

  final List<MediaItem> _items = <MediaItem>[];
  final Map<String, int> _durations = <String, int>{};
  final Map<String, String> _thumbs = <String, String>{};

  bool _loading = false;
  Directory? _cachedDir;

  List<MediaItem> get items => List<MediaItem>.unmodifiable(_items);
  bool get loading => _loading;
  bool get isEmpty => _items.isEmpty;

  List<MediaItem> photos() => _items.where((MediaItem item) => !item.isVideo).toList();
  List<MediaItem> videos() => _items.where((MediaItem item) => item.isVideo).toList();

  int get totalBytes => _items.fold<int>(0, (int sum, MediaItem item) => sum + item.sizeBytes);

  Future<Directory> mediaDirectory() async {
    final Directory? cached = _cachedDir;
    if (cached != null && await cached.exists()) return cached;
    final Directory? external = await getExternalStorageDirectory();
    final Directory base = external ?? await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/RecordDay');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  Future<void> refresh() async {
    _loading = true;
    notifyListeners();
    try {
      final Directory dir = await mediaDirectory();
      final List<FileSystemEntity> entries = await dir.list().toList();
      final List<MediaItem> found = <MediaItem>[];

      for (final FileSystemEntity entry in entries) {
        if (entry is! File) continue;
        final File file = entry;
        final String lower = file.path.toLowerCase();
        final bool isVideo = lower.endsWith('.mp4') || lower.endsWith('.mkv');
        final bool isImage = lower.endsWith('.jpg') ||
            lower.endsWith('.jpeg') ||
            lower.endsWith('.png') ||
            lower.endsWith('.webp');
        if (!isVideo && !isImage) continue;

        final FileStat stat = await file.stat();
        int durationMs = 0;
        if (isVideo) {
          durationMs = _durations[file.path] ?? 0;
          if (durationMs == 0) {
            final Map<String, dynamic>? info = await PlatformBridge.videoInfo(file.path);
            durationMs = (info?['durationMs'] as num?)?.toInt() ?? 0;
            _durations[file.path] = durationMs;
          }
        }
        found.add(MediaItem(
          path: file.path,
          isVideo: isVideo,
          sizeBytes: stat.size,
          modified: stat.modified,
          durationMs: durationMs,
        ));
      }

      found.sort((MediaItem a, MediaItem b) => b.modified.compareTo(a.modified));
      _items
        ..clear()
        ..addAll(found);
    } catch (_) {
      // Folder atau file tidak bisa dibaca - biarkan daftar lama tetap tampil.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<MediaItem?> importFile(String sourcePath, {required bool isVideo}) async {
    try {
      final File source = File(sourcePath);
      if (!await source.exists()) return null;
      final Directory dir = await mediaDirectory();
      final String lower = sourcePath.toLowerCase();
      final String extension = isVideo
          ? 'mp4'
          : lower.endsWith('.png')
              ? 'png'
              : lower.endsWith('.webp')
                  ? 'webp'
                  : 'jpg';
      final String fileName =
          'RecordDay_${DateTime.now().millisecondsSinceEpoch}.$extension';
      final File destination = File('${dir.path}/$fileName');
      await source.copy(destination.path);
      await PlatformBridge.saveToGallery(destination.path, isVideo: isVideo);
      await refresh();
      for (final MediaItem item in _items) {
        if (item.path == destination.path) return item;
      }
      return MediaItem(
        path: destination.path,
        isVideo: isVideo,
        sizeBytes: await destination.length(),
        modified: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(MediaItem item) async {
    try {
      final File file = File(item.path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Abaikan - file mungkin sudah dihapus pengguna.
    }
    _items.removeWhere((MediaItem entry) => entry.path == item.path);
    _durations.remove(item.path);
    _thumbs.remove(item.path);
    notifyListeners();
  }

  Future<String?> thumbnail(MediaItem item) async {
    if (!item.isVideo) return item.path;
    final String? cached = _thumbs[item.path];
    if (cached != null) return cached;
    final String? generated = await PlatformBridge.videoThumbnail(item.path);
    if (generated != null) _thumbs[item.path] = generated;
    return generated;
  }

  void clearThumbnailCache() {
    _thumbs.clear();
  }
}
