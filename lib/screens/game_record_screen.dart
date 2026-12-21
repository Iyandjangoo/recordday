import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/capture_mode.dart';
import '../core/formatters.dart';
import '../core/permissions.dart';
import '../core/settings.dart';
import '../services/platform_bridge.dart';
import '../services/screen_recorder.dart';
import '../theme.dart';
import '../widgets/countdown.dart';
import '../widgets/floating_recorder_controls.dart';
import '../widgets/soft_background.dart';
import 'gallery_screen.dart';

class GameRecordScreen extends StatefulWidget {
  const GameRecordScreen({super.key, this.autoStart = false});

  final bool autoStart;

  @override
  State<GameRecordScreen> createState() => _GameRecordScreenState();
}

class _GameRecordScreenState extends State<GameRecordScreen> {
  final ScreenRecorder _recorder = ScreenRecorder.instance;

  SupportedGame _game = SupportedGame.mobileLegends;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[]);
    super.dispose();
  }

  Future<bool> _ensureOverlayPermission() async {
    if (await AppPermissions.hasOverlayPermission()) return true;
    final bool granted = await AppPermissions.requestOverlayPermission();
    if (!granted && mounted) {
      _toast('Izinkan "Panel Melayang" dulu supaya bisa merekam.');
    }
    return granted;
  }

  Future<void> _start() async {
    if (_busy || _recorder.isRecording) return;
    setState(() => _busy = true);

    if (!await _ensureOverlayPermission()) {
      if (mounted) setState(() => _busy = false);
      return;
    }

    if (AppSettings.instance.antiLag) {
      await PlatformBridge.killBackgroundApps();
    }

    // Rekam game selalu landscape (ML, FF, PUBG).
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    await runCountdown(context);
    if (!mounted) return;

    final bool micGranted = await AppPermissions.microphoneGranted();
    final bool started = await _recorder.start(audio: micGranted && AppSettings.instance.audio.useMic);
    if (!mounted) return;
    setState(() => _busy = false);

    if (!started) {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[]);
      if (!mounted) return;
      _toast('Rekaman tidak bisa dimulai. Cek izin rekam layar.');
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) await PlatformBridge.minimizeApp();
    final bool opened = await PlatformBridge.openApp(_game.packageName);
    if (!mounted) return;
    if (!opened) {
      _toast('${_game.label} belum terpasang di HP ini');
    }
  }

  Future<void> _stop() async {
    final bool saved = await _recorder.stop() != null;
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[]);
    if (!mounted) return;
    _toast(saved ? 'Rekaman game tersimpan ke galeri' : 'Rekaman gagal disimpan');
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
                        const SizedBox(height: 14),
                        if (!_recorder.isActive) ...<Widget>[
                          const Text(
                            'Pilih Game',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                          ),
                          const SizedBox(height: 10),
                          _buildGamePicker(),
                          const SizedBox(height: 14),
                          _buildAntiLagCard(),
                          const SizedBox(height: 16),
                          _buildStartButton(),
                        ] else ...<Widget>[
                          _buildRecordingActions(),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_recorder.isRecording)
            FloatingRecorderControls(
              paused: _recorder.isPaused,
              onPauseResume: _pauseOrResume,
              onStop: _stop,
            ),
        ],
      ),
    );
  }

  Future<void> _pauseOrResume() async {
    if (!_recorder.isRecording) return;
    if (_recorder.isPaused) {
      final bool resumed = await _recorder.resume();
      if (!mounted) return;
      if (!resumed) _toast('Gagal melanjutkan rekaman');
    } else {
      final bool paused = await _recorder.pause();
      if (!mounted) return;
      if (!paused) _toast('Gagal menjeda rekaman');
    }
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
              Text('Rekam Game', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.ink)),
              Text('Anti lag untuk ML, FF & PUBG', style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(100),
          ),
          child: const Row(
            children: <Widget>[
              Icon(Icons.bolt_rounded, size: 14, color: AppColors.mintInk),
              SizedBox(width: 2),
              Text('ANTI LAG', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: AppColors.mintInk)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHero() {
    final bool active = _recorder.isActive;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1E88E5), Color(0xFF0D47A1)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x331565C0), blurRadius: 26, offset: Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(Icons.sports_esports_rounded, color: Colors.white, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'REKAM GAME',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      active ? 'Sedang merekam gameplay ${_game.label}' : 'Rekam gameplay tanpa lag',
                      style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active ? AppColors.recRed : Colors.white54,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      active ? 'REC' : 'SIAP',
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            formatStopwatch(_recorder.elapsed),
            style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1),
          ),
          const SizedBox(height: 3),
          Text(
            'Durasi Rekaman',
            style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 10),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _HeroPill(icon: Icons.hd_rounded, label: AppSettings.instance.quality.label),
              const SizedBox(width: 8),
              _HeroPill(
                icon: Icons.bolt_rounded,
                label: AppSettings.instance.antiLag ? 'Anti Lag ON' : 'Anti Lag OFF',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGamePicker() {
    return Row(
      children: <Widget>[
        for (final SupportedGame game in SupportedGame.values)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: game == SupportedGame.values.last ? 0 : 9),
              child: GestureDetector(
                onTap: () => setState(() => _game = game),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: _game == game ? game.color : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _game == game ? game.color : AppColors.line),
                    boxShadow: <BoxShadow>[
                      if (_game == game)
                        BoxShadow(color: game.color.withOpacity(0.25), blurRadius: 14, offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.sports_esports_rounded,
                        color: _game == game ? Colors.white : game.color,
                        size: 24,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        game.shortLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: _game == game ? Colors.white : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        game.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 8.5,
                          color: _game == game ? Colors.white70 : AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAntiLagCard() {
    final bool on = AppSettings.instance.antiLag;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.bolt_rounded, color: AppColors.mintInk, size: 21),
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Mode Anti Lag', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    Text('Optimalkan performa saat merekam game', style: TextStyle(fontSize: 10, color: AppColors.inkSoft)),
                  ],
                ),
              ),
              Switch(
                value: on,
                activeColor: AppColors.blue,
                onChanged: (bool value) => AppSettings.instance.setAntiLag(value),
              ),
            ],
          ),
          const Divider(height: 14, color: AppColors.line),
          _AntiLagRow(icon: Icons.layers_clear_rounded, label: 'Tutup app background', enabled: on),
          _AntiLagRow(icon: Icons.speed_rounded, label: 'Bitrate 8 Mbps (target)', enabled: on),
          _AntiLagRow(icon: Icons.animation, label: 'Animasi ringan', enabled: on),
          _AntiLagRow(icon: Icons.thermostat_rounded, label: 'Hemat panas Snapdragon 660', enabled: on),
        ],
      ),
    );
  }

  Widget _buildStartButton() {
    return SizedBox(
      height: 54,
      child: FilledButton.icon(
        onPressed: _busy ? null : _start,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.fiber_manual_record_rounded),
        label: Text(_busy ? 'Menyiapkan...' : 'Langsung Rekam'),
      ),
    );
  }

  Widget _buildRecordingActions() {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final bool opened = await PlatformBridge.openApp(_game.packageName);
                  if (!mounted) return;
                  if (!opened) _toast('${_game.label} belum terpasang');
                },
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text('Buka ${_game.shortLabel}'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.recRed),
                onPressed: _stop,
                icon: const Icon(Icons.stop_rounded),
                label: const Text('Stop'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (BuildContext _) => const GalleryScreen()),
            );
          },
          icon: const Icon(Icons.photo_library_rounded),
          label: const Text('Buka Galeri'),
        ),
      ],
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
        ],
      ),
    );
  }
}

class _AntiLagRow extends StatelessWidget {
  const _AntiLagRow({required this.icon, required this.label, required this.enabled});

  final IconData icon;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color color = enabled ? AppColors.ink : AppColors.inkSoft.withOpacity(0.5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 17, color: enabled ? AppColors.blue : AppColors.line),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ),
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
            size: 17,
            color: enabled ? AppColors.mintInk : AppColors.line,
          ),
        ],
      ),
    );
  }
}
