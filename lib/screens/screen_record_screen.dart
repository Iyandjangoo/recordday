import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatters.dart';
import '../core/permissions.dart';
import '../core/settings.dart';
import '../models/media_item.dart';
import '../services/platform_bridge.dart';
import '../services/screen_recorder.dart';
import '../theme.dart';
import '../widgets/countdown.dart';
import '../widgets/scribble_overlay.dart';
import '../widgets/setting_sheet.dart';
import '../widgets/soft_background.dart';
import 'gallery_screen.dart';

class ScreenRecordScreen extends StatefulWidget {
  const ScreenRecordScreen({super.key, this.autoStart = false});

  final bool autoStart;

  @override
  State<ScreenRecordScreen> createState() => _ScreenRecordScreenState();
}

class _ScreenRecordScreenState extends State<ScreenRecordScreen> {
  final ScreenRecorder _recorder = ScreenRecorder.instance;

  bool _mic = true;
  bool _deviceAudio = true;
  bool _busy = false;
  bool _showScribble = false;
  bool _fpsDialogShown = false;

  double _fps = 60;
  double? _temperature;

  Offset _panelOffset = Offset.zero;
  bool _panelPositioned = false;

  Timer? _monitorTimer;
  Timer? _temperatureTimer;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    _monitorTimer = Timer.periodic(const Duration(seconds: 2), (Timer timer) => _tickMonitor());
    _temperatureTimer = Timer.periodic(const Duration(seconds: 5), (Timer timer) => _readTemperature());
    _readTemperature();
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_panelPositioned) {
      final Size size = MediaQuery.of(context).size;
      _panelOffset = Offset(size.width - 90, size.height * 0.44);
      _panelPositioned = true;
    }
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    _monitorTimer?.cancel();
    _temperatureTimer?.cancel();
    super.dispose();
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;
    double total = 0;
    for (final FrameTiming timing in timings) {
      total += timing.totalSpan.inMicroseconds;
    }
    final double averageMs = total / timings.length / 1000;
    if (averageMs <= 0) return;
    _fps = (1000 / averageMs).clamp(1.0, 120.0).toDouble();
  }

  Future<void> _readTemperature() async {
    final double? value = await PlatformBridge.batteryTemperature();
    if (!mounted || value == null) return;
    setState(() => _temperature = value);
  }

  void _tickMonitor() {
    if (!mounted) return;
    setState(() {});
    final bool foreground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (_recorder.isRecording && foreground && _fps < 25 && !_fpsDialogShown) {
      _fpsDialogShown = true;
      _askLowerQuality();
    }
  }

  Future<void> _askLowerQuality() async {
    if (!mounted) return;
    final bool? lower = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('FPS turun', style: TextStyle(fontWeight: FontWeight.w800)),
          content: const Text(
            'FPS turun, mau turun ke 720p? Pengaturan 720p 30fps lebih ringan untuk rekaman berikutnya.',
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Tetap')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Turun ke 720p')),
          ],
        );
      },
    );
    if (lower == true) {
      AppSettings.instance.setQuality(VideoQuality.p720x30);
      if (mounted) _toast('Kualitas 720p 30fps aktif');
    }
  }

  Future<void> _start() async {
    if (_busy || _recorder.isRecording) return;
    setState(() => _busy = true);
    await runCountdown(context);
    if (!mounted) return;

    final bool micGranted = await AppPermissions.microphoneGranted();
    final bool wantsAudio = _mic || _deviceAudio;
    final bool started = await _recorder.start(audio: wantsAudio && micGranted);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _fpsDialogShown = false;
    });
    if (!started) {
      _toast('Rekaman layar tidak bisa dimulai. Pastikan izin rekam layar diberikan.');
    } else if (wantsAudio && !micGranted) {
      _toast('Izin mikrofon belum aktif - merekam tanpa audio.');
    }
  }

  Future<void> _stop() async {
    final MediaItem? item = await _recorder.stop();
    if (!mounted) return;
    if (item == null) {
      _toast('Rekaman gagal disimpan');
      return;
    }
    _showSavedSheet(item);
  }

  Future<void> _pauseOrResume() async {
    if (_recorder.isRecording) {
      final bool confirmed = await showConfirmSheet(
        context,
        title: 'Jeda rekaman?',
        message: 'Plugin rekam layar tidak punya pause asli. Segmen ini akan dihentikan dan langsung disimpan, lalu Lanjut memulai segmen baru.',
        confirmLabel: 'Jeda & simpan',
      );
      if (!confirmed) return;
      final MediaItem? saved = await _recorder.pauseSegment();
      if (!mounted) return;
      _toast(saved != null ? 'Segmen disimpan. Tap Lanjut untuk melanjutkan.' : 'Gagal menjeda');
    } else if (_recorder.isPaused) {
      final bool resumed = await _recorder.resumeSegment();
      if (!mounted) return;
      if (!resumed) _toast('Gagal melanjutkan rekaman');
    }
  }

  void _showSavedSheet(MediaItem item) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        final String duration = item.durationMs > 0 ? ' • ${formatDuration(item.duration)}' : '';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.check_circle_rounded, color: AppColors.mintInk),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Rekaman tersimpan',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.fileName}$duration • ${formatBytes(item.sizeBytes)}',
                  style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tersimpan otomatis ke galeri RecordDay dan Galeri HP.',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (BuildContext _) => const GalleryScreen()),
                    );
                  },
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Buka Galeri'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Share.shareXFiles(<XFile>[XFile(item.path)], text: 'Rekaman RecordDay');
                  },
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Bagikan'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickQuality() async {
    final VideoQuality? picked = await showChoiceSheet<VideoQuality>(
      context,
      title: 'Kualitas Video',
      selected: AppSettings.instance.quality,
      options: VideoQuality.values
          .map((VideoQuality value) => SheetOption<VideoQuality>(
                value: value,
                label: value.label,
                description: '${value.height}p • ${value.bitrateMbps} Mbps',
              ))
          .toList(),
    );
    if (picked != null) AppSettings.instance.setQuality(picked);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.skySoft,
      body: Stack(
        children: <Widget>[
          SoftBackground(
            child: SafeArea(
              bottom: false,
              child: AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_recorder, AppSettings.instance]),
                builder: (BuildContext context, Widget? _) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _buildHeader(),
                        const SizedBox(height: 16),
                        _buildHero(),
                        const SizedBox(height: 12),
                        _buildQualityRow(),
                        const SizedBox(height: 12),
                        _buildPreviewCard(),
                        const SizedBox(height: 12),
                        _buildAudioCard(),
                        const SizedBox(height: 12),
                        _buildStartButton(),
                        const SizedBox(height: 10),
                        const Row(
                          children: <Widget>[
                            Icon(Icons.info_outline_rounded, size: 15, color: AppColors.inkSoft),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Rekaman tersimpan otomatis ke galeri setelah berhenti.',
                                style: TextStyle(fontSize: 11.5, color: AppColors.inkSoft),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_recorder.isActive || _busy)
            Positioned(
              left: _panelOffset.dx,
              top: _panelOffset.dy,
              child: GestureDetector(
                onPanUpdate: (DragUpdateDetails details) {
                  final Size size = MediaQuery.of(context).size;
                  setState(() {
                    _panelOffset = Offset(
                      (_panelOffset.dx + details.delta.dx).clamp(8.0, size.width - 84).toDouble(),
                      (_panelOffset.dy + details.delta.dy).clamp(90.0, size.height - 220).toDouble(),
                    );
                  });
                },
                child: _buildFloatingPanel(),
              ),
            ),
          if (_showScribble)
            ScribbleOverlay(onClose: () => setState(() => _showScribble = false)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.line),
            ),
            child: const Icon(Icons.arrow_back_rounded, color: AppColors.ink, size: 20),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Rekam Layar', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.ink)),
              Text('Perekam Layar & Game', style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft)),
            ],
          ),
        ),
        IconButton(
          onPressed: () {
            showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (BuildContext ctx) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const <Widget>[
                        Text('Tips Rekam Layar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        SizedBox(height: 8),
                        Text('• Mulai rekam, lalu buka aplikasi atau game yang mau direkam.\n'
                            '• Panel melayang bisa digeser: Jeda, Stop, Corat-coret.\n'
                            '• Izin rekam layar diminta oleh sistem Android saat mulai.\n'
                            '• Rekaman otomatis masuk ke galeri saat berhenti.\n'
                            '• Untuk HP Snapdragon 660, 1080p 30fps adalah pilihan paling seimbang.'),
                      ],
                    ),
                  ),
                );
              },
            );
          },
          icon: const Icon(Icons.help_outline_rounded, color: AppColors.inkSoft),
        ),
      ],
    );
  }

  Widget _buildHero() {
    final bool recording = _recorder.isRecording;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppColors.blue, AppColors.darkBlue],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x332196F3), blurRadius: 26, offset: Offset(0, 12)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(17),
            ),
            child: const Icon(Icons.screen_share_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'REKAM LAYAR',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: recording ? AppColors.recRed : Colors.white54,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            recording ? 'REC' : (_recorder.isPaused ? 'JEDA' : 'SIAP'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  recording ? 'Sedang merekam layar kamu' : 'Siap merekam layar kamu',
                  style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11.5),
                ),
                const SizedBox(height: 6),
                Text(
                  formatStopwatch(_recorder.elapsed),
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1),
                ),
                const SizedBox(height: 2),
                Text(
                  'Durasi Rekaman',
                  style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityRow() {
    final VideoQuality quality = AppSettings.instance.quality;
    return Row(
      children: <Widget>[
        Expanded(
          child: _InfoCard(
            icon: Icons.monitor_rounded,
            value: quality.shortLabel,
            label: 'Kualitas',
            onTap: _pickQuality,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _InfoCard(
            icon: Icons.speed_rounded,
            value: '${quality.fps}fps',
            label: 'Frame Rate',
            onTap: _pickQuality,
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard() {
    return Container(
      height: 208,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFDCEBFF), Color(0xFFF0F7FF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD7E7FB)),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: 12,
            left: 12,
            child: _Pill(
              icon: _recorder.isRecording ? Icons.stop_rounded : Icons.fiber_manual_record_rounded,
              label: formatStopwatch(_recorder.elapsed),
              color: _recorder.isRecording ? AppColors.recRed : AppColors.inkSoft,
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: _Pill(
              icon: Icons.hd_rounded,
              label: '${AppSettings.instance.quality.shortLabel} • ${AppSettings.instance.quality.fps}fps',
              color: AppColors.blue,
            ),
          ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.phone_android_rounded, size: 46, color: AppColors.blue.withOpacity(0.5)),
                const SizedBox(height: 8),
                const Text(
                  'Pratinjau Layar',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Panel kontrol melayang aktif saat merekam',
                  style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Row(
              children: <Widget>[
                _Pill(icon: Icons.speed_rounded, label: 'FPS ${_fps.toStringAsFixed(0)}', color: AppColors.lilacInk),
                const SizedBox(width: 8),
                _Pill(
                  icon: Icons.thermostat_rounded,
                  label: _temperature == null ? '--°C' : '${_temperature!.toStringAsFixed(1)}°C',
                  color: AppColors.peachInk,
                ),
                const Spacer(),
                if (_recorder.isPaused)
                  const _Pill(icon: Icons.pause_rounded, label: 'Jeda', color: AppColors.lemonInk),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.graphic_eq_rounded, size: 18, color: AppColors.blue),
              SizedBox(width: 8),
              Text('Audio Rekaman', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _AudioChip(label: 'Mic', active: _mic, onTap: () => setState(() => _mic = !_mic)),
              const SizedBox(width: 8),
              _AudioChip(label: 'Suara HP', active: _deviceAudio, onTap: () => setState(() => _deviceAudio = !_deviceAudio)),
              const SizedBox(width: 8),
              _AudioChip(
                label: 'Keduanya',
                active: _mic && _deviceAudio,
                onTap: () => setState(() {
                  _mic = true;
                  _deviceAudio = true;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Suara HP mengikuti dukungan perangkat Android kamu.',
            style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _buildStartButton() {
    final bool recording = _recorder.isRecording;
    final bool paused = _recorder.isPaused;
    return SizedBox(
      height: 54,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: recording ? AppColors.recRed : AppColors.blue,
        ),
        onPressed: _busy
            ? null
            : recording
                ? _stop
                : paused
                    ? _pauseOrResume
                    : _start,
        icon: Icon(
          recording
              ? Icons.stop_rounded
              : paused
                  ? Icons.play_arrow_rounded
                  : Icons.fiber_manual_record_rounded,
        ),
        label: Text(
          recording
              ? 'Stop Perekaman'
              : paused
                  ? 'Lanjut Perekaman'
                  : 'Mulai Perekaman',
        ),
      ),
    );
  }

  Widget _buildFloatingPanel() {
    final bool recording = _recorder.isRecording;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x331565C0), blurRadius: 22, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _PanelButton(
            icon: recording ? Icons.pause_rounded : Icons.play_arrow_rounded,
            label: recording ? 'Jeda' : 'Lanjut',
            onTap: _pauseOrResume,
          ),
          const SizedBox(height: 10),
          _PanelButton(
            icon: Icons.stop_rounded,
            label: 'Stop',
            color: AppColors.recRed,
            onTap: _stop,
          ),
          const SizedBox(height: 10),
          _PanelButton(
            icon: Icons.brush_rounded,
            label: 'Corat',
            color: AppColors.blue,
            onTap: () => setState(() => _showScribble = true),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: AppColors.sky, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: AppColors.blue, size: 20),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: const TextStyle(fontSize: 10, color: AppColors.inkSoft)),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _AudioChip extends StatelessWidget {
  const _AudioChip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.blue : const Color(0xFFF3F8FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? AppColors.blue : AppColors.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppColors.inkSoft,
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}
