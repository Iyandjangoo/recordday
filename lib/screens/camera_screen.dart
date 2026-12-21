import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/capture_mode.dart';
import '../core/filters.dart';
import '../core/formatters.dart';
import '../core/settings.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/countdown.dart';
import '../widgets/media_thumb.dart';
import '../widgets/setting_sheet.dart';
import '../widgets/video_preview.dart';
import 'gallery_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.mode});

  final CaptureMode mode;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = <CameraDescription>[];
  int _cameraIndex = 0;
  bool _ready = false;
  String? _error;

  FlashMode _flash = FlashMode.off;
  int _timerSeconds = 0;
  FilterPreset _filter = FilterPreset.normal;
  double _aspect = 4 / 3;
  double _zoom = 1;

  bool _recording = false;
  bool _busy = false;
  Duration _recorded = Duration.zero;
  Timer? _recordTimer;

  String? _capturedPath;
  bool _capturedIsVideo = false;

  late CaptureMode _mode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mode = widget.mode;
    _initCameras();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_recording) return;
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      controller.dispose();
      _controller = null;
      if (mounted) setState(() => _ready = false);
    } else if (state == AppLifecycleState.resumed) {
      _openCamera();
    }
  }

  Future<void> _initCameras() async {
    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() => _error = 'Kamera tidak ditemukan di perangkat ini.');
        return;
      }
      _cameras = cameras;
      final int back = cameras.indexWhere(
        (CameraDescription camera) => camera.lensDirection == CameraLensDirection.back,
      );
      _cameraIndex = back >= 0 ? back : 0;
      await _openCamera();
    } catch (_) {
      if (mounted) setState(() => _error = 'Kamera tidak bisa dibuka. Cek izin kamera.');
    }
  }

  Future<void> _openCamera() async {
    if (_cameras.isEmpty) return;
    final CameraController? old = _controller;
    if (old != null) await old.dispose();
    if (mounted) setState(() => _ready = false);

    final ResolutionPreset preset = AppSettings.instance.quality.height >= 1080
        ? ResolutionPreset.veryHigh
        : ResolutionPreset.high;
    final CameraController controller = CameraController(
      _cameras[_cameraIndex],
      preset,
      enableAudio: true,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
    } on CameraException {
      try {
        await controller.dispose();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _error = 'Kamera tidak bisa dibuka. Coba tutup aplikasi lain yang memakai kamera.';
          _ready = false;
        });
      }
      return;
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _controller = controller;
      _ready = true;
      _error = null;
      _zoom = 1;
    });
    try {
      await controller.setFlashMode(_flash);
    } catch (_) {}
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _recording) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _openCamera();
  }

  Future<void> _setZoom(double value) async {
    final CameraController? controller = _controller;
    if (controller == null) return;
    try {
      final double min = await controller.getMinZoomLevel();
      final double max = await controller.getMaxZoomLevel();
      final double target = value.clamp(min, max <= 0 ? 1.0 : max).toDouble();
      await controller.setZoomLevel(target);
      if (mounted) setState(() => _zoom = value);
    } catch (_) {}
  }

  void _cycleFlash() {
    final FlashMode next = _flash == FlashMode.off
        ? FlashMode.auto
        : _flash == FlashMode.auto
            ? FlashMode.torch
            : FlashMode.off;
    _controller?.setFlashMode(next);
    setState(() => _flash = next);
  }

  String get _flashLabel => _flash == FlashMode.off
      ? 'Off'
      : _flash == FlashMode.auto
          ? 'Auto'
          : 'On';

  IconData get _flashIcon => _flash == FlashMode.off
      ? Icons.flash_off_rounded
      : _flash == FlashMode.auto
          ? Icons.flash_auto_rounded
          : Icons.flash_on_rounded;

  void _cycleTimer() {
    setState(() {
      _timerSeconds = _timerSeconds == 0
          ? 3
          : _timerSeconds == 3
              ? 5
              : _timerSeconds == 5
                  ? 10
                  : 0;
    });
  }

  void _cycleAspect() {
    setState(() {
      if (_aspect == 1) {
        _aspect = 4 / 3;
      } else if (_aspect == 4 / 3) {
        _aspect = 9 / 16;
      } else {
        _aspect = 1;
      }
    });
  }

  String get _aspectLabel => _aspect == 1
      ? '1:1'
      : (_aspect - 4 / 3).abs() < 0.01
          ? '4:3'
          : '9:16';

  Future<void> _takePhoto() async {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized || _busy) return;

    if (_timerSeconds > 0) {
      await runCountdown(context, from: _timerSeconds);
      if (!mounted) return;
    }

    setState(() => _busy = true);
    try {
      final XFile shot = await controller.takePicture();
      final String? processed = await processImage(
        shot.path,
        filter: _filter,
        aspectRatio: _aspect,
      );
      if (!mounted) return;
      setState(() {
        _capturedPath = processed ?? shot.path;
        _capturedIsVideo = false;
      });
    } catch (_) {
      _toast('Gagal mengambil foto');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleVideo() async {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized || _busy) return;

    if (_recording) {
      setState(() => _busy = true);
      _recordTimer?.cancel();
      try {
        final XFile file = await controller.stopVideoRecording();
        if (!mounted) return;
        setState(() {
          _recording = false;
          _capturedPath = file.path;
          _capturedIsVideo = true;
        });
      } catch (_) {
        _toast('Gagal menyimpan video');
        if (mounted) setState(() => _recording = false);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    if (_timerSeconds > 0) {
      await runCountdown(context, from: _timerSeconds);
      if (!mounted) return;
    }

    try {
      await controller.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _recording = true;
        _recorded = Duration.zero;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
        if (mounted) setState(() => _recorded += const Duration(seconds: 1));
      });
    } catch (_) {
      _toast('Tidak bisa merekam video');
    }
  }

  Future<void> _saveCapture() async {
    final String? path = _capturedPath;
    if (path == null) return;
    final MediaItem? item = await MediaLibrary.instance.importFile(path, isVideo: _capturedIsVideo);
    if (!mounted) return;
    setState(() => _capturedPath = null);
    _toast(item != null ? 'Tersimpan ke galeri RecordDay' : 'Gagal menyimpan');
  }

  Future<void> _shareCapture() async {
    final String? path = _capturedPath;
    if (path == null) return;
    try {
      await Share.shareXFiles(<XFile>[XFile(path)], text: 'Hasil rekaman RecordDay');
    } catch (_) {
      _toast('Tidak bisa membagikan file ini');
    }
  }

  Future<void> _discardCapture() async {
    final String? path = _capturedPath;
    if (path != null) {
      try {
        final File file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _capturedPath = null);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleClose() async {
    if (_recording) {
      final bool stop = await showConfirmSheet(
        context,
        title: 'Hentikan rekaman?',
        message: 'Video yang sedang direkam akan dihentikan lalu bisa kamu simpan.',
        confirmLabel: 'Hentikan',
      );
      if (!stop) return;
      await _toggleVideo();
      return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (_error != null)
            _buildError()
          else if (!_ready || _controller == null)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else
            _buildPreview(),
          if (_ready && _capturedPath == null) _buildTopBar(),
          if (_ready && _capturedPath == null) _buildZoomRail(),
          if (_ready && _capturedPath == null) _buildBottomPanel(),
          if (_recording) _buildRecBadge(),
          if (_busy && !_recording)
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          if (_capturedPath != null) _buildReview(),
        ],
      ),
    );
  }

  Widget _buildError() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.no_photography_rounded, color: Colors.white54, size: 54),
            const SizedBox(height: 14),
            Text(
              _error ?? 'Kamera tidak tersedia',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Kembali')),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final CameraController controller = _controller!;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Center(
          child: ColorFiltered(
            colorFilter: _filter.colorFilter,
            child: CameraPreview(controller),
          ),
        ),
        if (_mode == CaptureMode.photo)
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: AspectRatio(
                  aspectRatio: _aspect,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white38, width: 1.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Row(
            children: <Widget>[
              _RoundButton(icon: Icons.close_rounded, onTap: _handleClose),
              const SizedBox(width: 8),
              _RoundButton(icon: _flashIcon, label: _flashLabel, onTap: _cycleFlash),
              const Spacer(),
              Row(
                children: <Widget>[
                  _ModeTab(
                    label: 'FOTO',
                    active: _mode == CaptureMode.photo,
                    onTap: () => setState(() => _mode = CaptureMode.photo),
                  ),
                  const SizedBox(width: 16),
                  _ModeTab(
                    label: 'VIDEO',
                    active: _mode == CaptureMode.video,
                    onTap: () => setState(() => _mode = CaptureMode.video),
                  ),
                ],
              ),
              const Spacer(),
              if (_mode == CaptureMode.photo) ...<Widget>[
                _RoundButton(
                  icon: Icons.aspect_ratio_rounded,
                  label: _aspectLabel,
                  onTap: _cycleAspect,
                ),
                const SizedBox(width: 8),
              ],
              _RoundButton(
                icon: Icons.timer_outlined,
                label: _timerSeconds == 0 ? 'Off' : '${_timerSeconds}s',
                onTap: _cycleTimer,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildZoomRail() {
    return Positioned(
      right: 12,
      bottom: 240,
      child: Column(
        children: <Widget>[
          for (final double value in <double>[1, 2, 4]) _ZoomChip(
            value: value,
            active: (_zoom - value).abs() < 0.01,
            onTap: () => _setZoom(value),
          ),
        ],
      ),
    );
  }

  Widget _buildRecBadge() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 74,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.55),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.recRed),
              ),
              const SizedBox(width: 8),
              Text(
                formatStopwatch(_recorded),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.only(top: 30),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Colors.transparent, Colors.black.withOpacity(0.88)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildFilterRail(),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Row(
                  children: <Widget>[
                    _GalleryChip(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (BuildContext _) => const GalleryScreen()),
                        );
                      },
                    ),
                    const Spacer(),
                    _buildShutter(),
                    const Spacer(),
                    _RoundButton(icon: Icons.flip_camera_android_rounded, onTap: _flipCamera, large: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShutter() {
    final bool videoMode = _mode == CaptureMode.video;
    return GestureDetector(
      onTap: videoMode ? _toggleVideo : _takePhoto,
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: _recording ? 30 : 58,
            height: _recording ? 30 : 58,
            decoration: BoxDecoration(
              color: videoMode ? AppColors.recRed : Colors.white,
              shape: _recording ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: _recording ? BorderRadius.circular(8) : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterRail() {
    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: FilterPreset.values.length,
        separatorBuilder: (BuildContext context, int index) => const SizedBox(width: 14),
        itemBuilder: (BuildContext context, int index) {
          final FilterPreset preset = FilterPreset.values[index];
          final bool active = preset == _filter;
          return GestureDetector(
            onTap: () => setState(() => _filter = preset),
            child: Column(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: active ? AppColors.blue : Colors.white70,
                      width: active ? 2.5 : 1.4,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        preset == FilterPreset.mono ? Colors.grey : const Color(0xFF90CAF9),
                        preset == FilterPreset.beauty
                            ? const Color(0xFFFFB4A2)
                            : preset == FilterPreset.cinematic
                                ? const Color(0xFF1A237E)
                                : const Color(0xFF1565C0),
                      ],
                    ),
                  ),
                  child: Icon(
                    preset == FilterPreset.mono
                        ? Icons.contrast_rounded
                        : preset == FilterPreset.beauty
                            ? Icons.face_retouching_natural_rounded
                            : preset == FilterPreset.cinematic
                                ? Icons.movie_filter_rounded
                                : Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  preset.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: active ? Colors.white : Colors.white70,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildReview() {
    final String path = _capturedPath!;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Expanded(
                child: Center(
                  child: _capturedIsVideo
                      ? VideoPreview(path: path, autoPlay: true)
                      : Image.file(File(path), fit: BoxFit.contain),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saveCapture,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Simpan'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white30),
                        ),
                        onPressed: _discardCapture,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Hapus'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white30),
                        ),
                        onPressed: _shareCapture,
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onTap,
    this.label,
    this.large = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final double size = large ? 52 : 44;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withOpacity(0.35),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, color: Colors.white, size: large ? 24 : 20),
            if (label != null)
              Text(
                label!,
                style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : Colors.white60,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: active ? 26 : 0,
            height: 3,
            decoration: BoxDecoration(
              color: AppColors.blue,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomChip extends StatelessWidget {
  const _ZoomChip({required this.value, required this.active, required this.onTap});

  final double value;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        width: 38,
        padding: const EdgeInsets.symmetric(vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.black.withOpacity(0.35),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          '${value.toInt()}x',
          style: TextStyle(
            color: active ? AppColors.ink : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 10,
          ),
        ),
      ),
    );
  }
}

class _GalleryChip extends StatelessWidget {
  const _GalleryChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<MediaItem> items = MediaLibrary.instance.items;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white54, width: 1.5),
          color: Colors.white12,
        ),
        clipBehavior: Clip.antiAlias,
        child: items.isEmpty
            ? const Icon(Icons.photo_library_rounded, color: Colors.white70)
            : MediaThumb(item: items.first),
      ),
    );
  }
}
