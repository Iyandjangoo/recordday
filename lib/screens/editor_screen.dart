import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../core/filters.dart';
import '../core/formatters.dart';
import '../core/image_export.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../services/platform_bridge.dart';
import '../theme.dart';
import '../widgets/setting_sheet.dart';

class _Layer {
  _Layer({
    required this.content,
    required this.isSticker,
    this.position = const Offset(0.5, 0.5),
    this.color = Colors.white,
    this.fontSize = 28,
  });

  String content;
  bool isSticker;
  Offset position;
  Color color;
  double fontSize;
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.item});

  final MediaItem item;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  final List<_Layer> _layers = <_Layer>[];

  FilterPreset _filter = FilterPreset.normal;
  double _aspect = 4 / 3;
  bool _saving = false;

  VideoPlayerController? _video;
  RangeValues _trim = const RangeValues(0, 1);
  double _speed = 1;
  bool _exporting = false;

  static const List<String> _stickers = <String>[
    '😀', '😎', '🔥', '❤️', '⭐', '🎉',
    '📸', '🎮', '💙', '✅', '😂', '👑',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    final VideoPlayerController controller = VideoPlayerController.file(File(widget.item.path));
    try {
      await controller.initialize();
    } catch (_) {
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _video = controller;
      final double max = controller.value.duration.inMilliseconds.toDouble();
      _trim = RangeValues(0, max <= 0 ? 1.0 : max);
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickFilter() async {
    final FilterPreset? picked = await showChoiceSheet<FilterPreset>(
      context,
      title: 'Filter',
      selected: _filter,
      options: FilterPreset.values
          .map((FilterPreset value) => SheetOption<FilterPreset>(value: value, label: value.label))
          .toList(),
    );
    if (picked != null) setState(() => _filter = picked);
  }

  Future<void> _addText() async {
    final TextEditingController controller = TextEditingController();
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('Tambah Teks', style: TextStyle(fontWeight: FontWeight.w800)),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(hintText: 'Tulis sesuatu...'),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
              child: const Text('Tambah'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (text == null || text.isEmpty || !mounted) return;
    setState(() => _layers.add(_Layer(content: text, isSticker: false)));
  }

  Future<void> _addSticker() async {
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Pilih Stiker', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    for (final String sticker in _stickers)
                      GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(sticker),
                        child: Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F8FF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(sticker, style: const TextStyle(fontSize: 26)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() => _layers.add(_Layer(content: picked, isSticker: true, fontSize: 42)));
  }

  void _cycleAspect() {
    setState(() {
      if ((_aspect - 4 / 3).abs() < 0.01) {
        _aspect = 1;
      } else if ((_aspect - 1).abs() < 0.01) {
        _aspect = 9 / 16;
      } else {
        _aspect = 4 / 3;
      }
    });
  }

  Future<void> _savePhoto() async {
    if (_saving) return;
    setState(() => _saving = true);
    final String? path = await exportWidgetToPng(_canvasKey, pixelRatio: 3);
    if (path != null) {
      await MediaLibrary.instance.importFile(path, isVideo: false);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _toast(path != null ? 'Foto tersimpan ke galeri' : 'Gagal menyimpan foto');
  }

  Future<void> _sharePhoto() async {
    final String? path = await exportWidgetToPng(_canvasKey, pixelRatio: 3);
    if (path == null) {
      _toast('Gagal menyiapkan file');
      return;
    }
    try {
      await Share.shareXFiles(<XFile>[XFile(path)], text: 'Edit RecordDay');
    } catch (_) {
      _toast('Tidak bisa membagikan file ini');
    }
  }

  Future<void> _exportVideo() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final Directory dir = await getTemporaryDirectory();
    final String output = '${dir.path}/recordday_edit_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final String? result = await PlatformBridge.exportVideo(
      inputPath: widget.item.path,
      outputPath: output,
      startMs: _trim.start.round(),
      endMs: _trim.end.round(),
      speed: _speed,
    );
    if (!mounted) return;
    if (result != null) {
      await MediaLibrary.instance.importFile(result, isVideo: true);
      if (!mounted) return;
      _toast('Video hasil edit tersimpan ke galeri');
    } else {
      _toast('Gagal memproses video');
    }
    setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item.isVideo ? 'Edit Video' : 'Edit Foto'),
        actions: <Widget>[
          if (!widget.item.isVideo) ...<Widget>[
            IconButton(onPressed: _sharePhoto, icon: const Icon(Icons.share_rounded)),
            IconButton(
              onPressed: _saving ? null : _savePhoto,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.download_rounded, color: AppColors.blue),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: widget.item.isVideo ? _buildVideoEditor() : _buildPhotoEditor(),
      ),
    );
  }

  Widget _buildPhotoEditor() {
    return Column(
      children: <Widget>[
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildPhotoCanvas(),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  _ToolButton(icon: Icons.auto_awesome_rounded, label: 'Filter', onTap: _pickFilter),
                  _ToolButton(icon: Icons.text_fields_rounded, label: 'Teks', onTap: _addText),
                  _ToolButton(icon: Icons.emoji_emotions_rounded, label: 'Stiker', onTap: _addSticker),
                  _ToolButton(icon: Icons.crop_rounded, label: 'Rasio', onTap: _cycleAspect),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sharePhoto,
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Bagikan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _savePhoto,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoCanvas() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double height = width / _aspect;
        return RepaintBoundary(
          key: _canvasKey,
          child: ClipRect(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ColorFiltered(
                    colorFilter: _filter.colorFilter,
                    child: Image.file(File(widget.item.path), fit: BoxFit.cover),
                  ),
                  for (int i = 0; i < _layers.length; i++) _buildLayer(i, width, height),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLayer(int index, double width, double height) {
    final _Layer layer = _layers[index];
    return Positioned(
      left: layer.position.dx * width - 50,
      top: layer.position.dy * height - 24,
      child: GestureDetector(
        onPanUpdate: (DragUpdateDetails details) {
          setState(() {
            layer.position = Offset(
              (layer.position.dx + details.delta.dx / width).clamp(0.0, 1.0).toDouble(),
              (layer.position.dy + details.delta.dy / height).clamp(0.0, 1.0).toDouble(),
            );
          });
        },
        onLongPress: () {
          setState(() => _layers.removeAt(index));
          _toast('Layer dihapus');
        },
        child: SizedBox(
          width: 100,
          child: layer.isSticker
              ? Text(layer.content, textAlign: TextAlign.center, style: TextStyle(fontSize: layer.fontSize))
              : Text(
                  layer.content,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: layer.color,
                    fontSize: layer.fontSize,
                    fontWeight: FontWeight.w800,
                    shadows: const <Shadow>[Shadow(color: Colors.black54, blurRadius: 4)],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildVideoEditor() {
    final VideoPlayerController? controller = _video;
    final double maxMs = controller == null || controller.value.duration.inMilliseconds <= 0
        ? 1.0
        : controller.value.duration.inMilliseconds.toDouble();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            color: Colors.black,
            child: controller == null
                ? const SizedBox(height: 220, child: Center(child: CircularProgressIndicator(color: Colors.white)))
                : AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        VideoPlayer(controller),
                        AnimatedBuilder(
                          animation: controller,
                          builder: (BuildContext context, Widget? _) {
                            return IconButton(
                              onPressed: () {
                                if (controller.value.isPlaying) {
                                  controller.pause();
                                } else {
                                  controller.play();
                                }
                              },
                              icon: Icon(
                                controller.value.isPlaying
                                    ? Icons.pause_circle_rounded
                                    : Icons.play_circle_rounded,
                                size: 54,
                                color: Colors.white70,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        _EditorCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text('Potong', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink)),
                  const Spacer(),
                  Text(
                    '${_msToDuration(_trim.start)} - ${_msToDuration(_trim.end)}',
                    style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
                  ),
                ],
              ),
              RangeSlider(
                values: _trim,
                max: maxMs,
                activeColor: AppColors.blue,
                inactiveColor: AppColors.sky,
                onChanged: (RangeValues values) {
                  setState(() => _trim = values);
                  controller?.seekTo(Duration(milliseconds: values.start.round()));
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _EditorCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Kecepatan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink)),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (final double speed in <double>[0.5, 1, 1.5, 2])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _speed = speed);
                          controller?.setPlaybackSpeed(speed);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: _speed == speed ? AppColors.blue : Colors.white,
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(color: _speed == speed ? AppColors.blue : AppColors.line),
                          ),
                          child: Text(
                            '${speed}x',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _speed == speed ? Colors.white : AppColors.inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.lemon,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline_rounded, size: 18, color: AppColors.lemonInk),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Potong & kecepatan diproses langsung di HP tanpa upload. Teks, stiker, musik dan filter video butuh encoder ulang - saat ini tersedia di mode Foto.',
                  style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF7A5B00)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _exporting || controller == null ? null : _exportVideo,
          icon: _exporting
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_alt_rounded),
          label: Text(_exporting ? 'Memproses...' : 'Simpan Hasil Edit'),
        ),
      ],
    );
  }

  String _msToDuration(double ms) => formatDuration(Duration(milliseconds: ms.round()));
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.sky,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.blue, size: 22),
              ),
              const SizedBox(height: 5),
              Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorCard extends StatelessWidget {
  const _EditorCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }
}
