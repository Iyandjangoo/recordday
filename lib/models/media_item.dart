class MediaItem {
  const MediaItem({
    required this.path,
    required this.isVideo,
    required this.sizeBytes,
    required this.modified,
    this.durationMs = 0,
  });

  final String path;
  final bool isVideo;
  final int sizeBytes;
  final DateTime modified;
  final int durationMs;

  String get fileName {
    final List<String> parts = path.split('/');
    return parts.isEmpty ? path : parts.last;
  }

  Duration get duration => Duration(milliseconds: durationMs);

  String get typeLabel => isVideo ? 'VIDEO' : 'FOTO';

  MediaItem copyWith({int? durationMs}) {
    return MediaItem(
      path: path,
      isVideo: isVideo,
      sizeBytes: sizeBytes,
      modified: modified,
      durationMs: durationMs ?? this.durationMs,
    );
  }
}
