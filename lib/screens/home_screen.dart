import 'package:flutter/material.dart';

import '../core/capture_mode.dart';
import '../core/formatters.dart';
import '../core/permissions.dart';
import '../core/settings.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/media_thumb.dart';
import '../widgets/permission_dialog.dart';
import '../widgets/record_button.dart';
import '../widgets/section_header.dart';
import '../widgets/setting_sheet.dart';
import '../widgets/soft_background.dart';
import 'media_viewer_screen.dart';

typedef OpenModeCallback = Future<void> Function(BuildContext context, CaptureMode mode);

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenMode,
    required this.onOpenGallery,
    required this.onOpenSettings,
  });

  final OpenModeCallback onOpenMode;
  final VoidCallback onOpenGallery;
  final VoidCallback onOpenSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AppSettings _settings = AppSettings.instance;
  final MediaLibrary _library = MediaLibrary.instance;

  late final Listenable _merged = Listenable.merge(<Listenable>[_settings, _library]);

  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _library.refresh();
    _refreshPermissionState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowIntro());
  }

  Future<void> _refreshPermissionState() async {
    final AppPermissionStatus status = await AppPermissions.check();
    if (!mounted) return;
    setState(() => _denied = !status.canRecord);
  }

  Future<void> _maybeShowIntro() async {
    if (_settings.permissionPrompted || !mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    final bool? allow = await showPermissionIntro(context);
    _settings.markPermissionPrompted();
    if (allow == true) {
      await AppPermissions.requestAll();
      await _refreshPermissionState();
    }
  }

  Future<void> _requestPermissions() async {
    final AppPermissionStatus status = await AppPermissions.requestAll();
    if (!mounted) return;
    setState(() => _denied = !status.canRecord);
    if (!status.canRecord) {
      final bool opened = await AppPermissions.openSettings();
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Buka Pengaturan > Aplikasi > RecordDay > Izin')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SoftBackground(
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _merged,
          builder: (BuildContext context, Widget? _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _buildHeader(),
                  if (_denied) ...<Widget>[
                    const SizedBox(height: 12),
                    _PermissionBanner(onAllow: _requestPermissions),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Mau Rekam Apa',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, height: 1.08, color: AppColors.ink),
                  ),
                  const Text(
                    'Hari Ini?',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, height: 1.08, color: AppColors.blue),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pilih mode, atur kualitas, langsung\nrekam dengan mudah.',
                    style: TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.inkSoft),
                  ),
                  const SizedBox(height: 10),
                  _buildRecordHero(),
                  const SizedBox(height: 18),
                  _buildPanel(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        const BrandRow(size: 44),
        const Spacer(),
        _CircleAction(
          icon: Icons.notifications_none_rounded,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Belum ada notifikasi baru')),
            );
          },
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: widget.onOpenSettings,
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: <Color>[Color(0xFF64B5F6), AppColors.darkBlue]),
            ),
            child: const Icon(Icons.person_rounded, color: Colors.white, size: 22),
          ),
        ),
      ],
    );
  }

  Widget _buildRecordHero() {
    return Center(
      child: Column(
        children: <Widget>[
          BigRecordButton(onTap: () => widget.onOpenMode(context, _settings.lastMode)),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const RedDot(),
              const SizedBox(width: 8),
              Text(
                'MULAI REKAM',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                  color: AppColors.ink.withOpacity(0.9),
                ),
              ),
              const SizedBox(width: 8),
              const RedDot(),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ketuk untuk mulai ${_settings.lastMode.label.toLowerCase()}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x142196F3), blurRadius: 30, offset: Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              for (final CaptureMode mode in CaptureMode.values)
                Expanded(child: _ModeTile(mode: mode, onTap: () => widget.onOpenMode(context, mode))),
            ],
          ),
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Pengaturan Cepat',
            actionLabel: 'Lihat Semua',
            onAction: widget.onOpenSettings,
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(child: _qualityCard()),
              const SizedBox(width: 10),
              Expanded(child: _frameRateCard()),
            ],
          ),
          const SizedBox(height: 10),
          _audioCard(),
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Galeri Terakhir',
            actionLabel: 'Lihat Semua',
            onAction: widget.onOpenGallery,
          ),
          const SizedBox(height: 8),
          _lastGallery(),
        ],
      ),
    );
  }

  Widget _qualityCard() {
    return _SettingCard(
      icon: Icons.hd_rounded,
      title: 'Kualitas Video',
      value: _settings.quality.label,
      onTap: () async {
        final VideoQuality? picked = await showChoiceSheet<VideoQuality>(
          context,
          title: 'Kualitas Video',
          selected: _settings.quality,
          options: VideoQuality.values
              .map((VideoQuality value) => SheetOption<VideoQuality>(
                    value: value,
                    label: value.label,
                    description: '${value.height}p • ${value.bitrateMbps} Mbps',
                  ))
              .toList(),
        );
        if (picked != null) _settings.setQuality(picked);
      },
    );
  }

  Widget _frameRateCard() {
    return _SettingCard(
      icon: Icons.speed_rounded,
      title: 'Frame Rate',
      value: '${_settings.quality.fps} fps',
      onTap: () async {
        final int? picked = await showChoiceSheet<int>(
          context,
          title: 'Frame Rate',
          selected: _settings.quality.fps,
          options: const <SheetOption<int>>[
            SheetOption<int>(value: 30, label: '30 fps', description: 'Paling stabil & hemat baterai'),
            SheetOption<int>(value: 60, label: '60 fps', description: 'Lebih halus, khusus 720p'),
          ],
        );
        if (picked != null) _settings.setFrameRate(picked);
      },
    );
  }

  Widget _audioCard() {
    return _SettingCard(
      icon: Icons.mic_rounded,
      title: 'Audio',
      value: _settings.audio.label,
      onTap: () async {
        final AudioChoice? picked = await showChoiceSheet<AudioChoice>(
          context,
          title: 'Sumber Audio',
          selected: _settings.audio,
          options: const <SheetOption<AudioChoice>>[
            SheetOption<AudioChoice>(value: AudioChoice.mic, label: 'Mic', description: 'Suara kamu lewat mikrofon'),
            SheetOption<AudioChoice>(value: AudioChoice.device, label: 'Suara HP', description: 'Suara dari perangkat'),
            SheetOption<AudioChoice>(value: AudioChoice.both, label: 'Keduanya', description: 'Mic + suara perangkat'),
          ],
        );
        if (picked != null) _settings.setAudio(picked);
      },
    );
  }

  Widget _lastGallery() {
    final List<MediaItem> items = _library.items.take(3).toList();
    if (items.isEmpty) {
      return GestureDetector(
        onTap: widget.onOpenGallery,
        child: Container(
          height: 92,
          decoration: BoxDecoration(
            color: const Color(0xFFF7FAFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: const Center(
            child: Text(
              'Belum ada rekaman • Yuk mulai rekam!',
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 92,
      child: Row(
        children: <Widget>[
          for (final MediaItem item in items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _thumbTile(item),
              ),
            ),
          Expanded(child: _seeAllTile()),
        ],
      ),
    );
  }

  Widget _thumbTile(MediaItem item) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (BuildContext _) => MediaViewerScreen(item: item)),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            MediaThumb(item: item),
            Positioned(
              left: 5,
              top: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.typeLabel,
                  style: const TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (item.isVideo)
              Positioned(
                right: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    formatDuration(item.duration),
                    style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _seeAllTile() {
    return GestureDetector(
      onTap: widget.onOpenGallery,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[AppColors.blue, AppColors.darkBlue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.grid_view_rounded, color: Colors.white, size: 22),
            SizedBox(height: 6),
            Text('Lihat Semua', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.mode, required this.onTap});

  final CaptureMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: mode.tint,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(mode.icon, color: mode.accent, size: 25),
            ),
            const SizedBox(height: 7),
            Text(
              mode.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 10.5, height: 1.15, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F8FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE3EEFB)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: AppColors.blue, size: 21),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(fontSize: 10, color: AppColors.inkSoft, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.inkSoft, size: 20),
          ],
        ),
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.line),
        ),
        child: Icon(icon, color: AppColors.ink, size: 21),
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD6D2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.lock_outline_rounded, color: AppColors.recRed, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Izin Ditolak - Klik untuk Izinkan',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                  onPressed: onAllow,
                  child: const Text('Izinkan'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => AppPermissions.openSettings(),
                  child: const Text('Buka Pengaturan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
