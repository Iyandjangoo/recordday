import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Pemutar video ringan dengan tap untuk play/pause.
class VideoPreview extends StatefulWidget {
  const VideoPreview({super.key, required this.path, this.autoPlay = false});

  final String path;
  final bool autoPlay;

  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  VideoPlayerController? _controller;
  bool _playing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    final VideoPlayerController controller = VideoPlayerController.file(File(widget.path));
    try {
      await controller.initialize();
    } catch (_) {
      if (mounted) setState(() => _error = 'Video tidak bisa diputar');
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    controller.addListener(_onControllerChanged);
    setState(() => _controller = controller);
    if (widget.autoPlay) controller.play();
  }

  void _onControllerChanged() {
    final VideoPlayerController? controller = _controller;
    if (controller == null || !mounted) return;
    if (_playing != controller.value.isPlaying) {
      setState(() => _playing = controller.value.isPlaying);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? controller = _controller;
    if (_error != null) {
      return Center(
        child: Text(_error!, style: const TextStyle(color: Colors.white70)),
      );
    }
    if (controller == null) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return GestureDetector(
      onTap: () {
        if (controller.value.isPlaying) {
          controller.pause();
        } else {
          controller.play();
        }
      },
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          AspectRatio(
            aspectRatio: controller.value.aspectRatio == 0 ? 9 / 16 : controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
          if (!_playing)
            const Icon(Icons.play_circle_fill_rounded, size: 68, color: Colors.white70),
        ],
      ),
    );
  }
}
