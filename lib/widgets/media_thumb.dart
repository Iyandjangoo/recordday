import 'dart:io';

import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';

/// Thumbnail foto/video dengan cache future agar tidak flicker.
class MediaThumb extends StatefulWidget {
  const MediaThumb({super.key, required this.item, this.fit = BoxFit.cover});

  final MediaItem item;
  final BoxFit fit;

  @override
  State<MediaThumb> createState() => _MediaThumbState();
}

class _MediaThumbState extends State<MediaThumb> {
  Future<String?>? _future;

  @override
  void initState() {
    super.initState();
    _future = MediaLibrary.instance.thumbnail(widget.item);
  }

  @override
  void didUpdateWidget(covariant MediaThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.path != widget.item.path) {
      _future = MediaLibrary.instance.thumbnail(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final String? path = snapshot.data;
        if (path == null) {
          return Container(
            color: const Color(0xFFEAF3FF),
            child: Center(
              child: Icon(
                widget.item.isVideo ? Icons.videocam_rounded : Icons.photo_rounded,
                color: AppColors.blue,
              ),
            ),
          );
        }
        return Image.file(
          File(path),
          fit: widget.fit,
          errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
            return Container(
              color: const Color(0xFFEAF3FF),
              child: const Center(child: Icon(Icons.broken_image_rounded, color: AppColors.blue)),
            );
          },
        );
      },
    );
  }
}
