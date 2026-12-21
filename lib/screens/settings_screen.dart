import 'dart:io';

import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/permissions.dart';
import '../core/settings.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/setting_sheet.dart';
import '../widgets/soft_background.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _pickQuality(BuildContext context) async {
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

  Future<void> _pickFrameRate(BuildContext context) async {
    final int? picked = await showChoiceSheet<int>(
      context,
      title: 'Frame Rate',
      selected: AppSettings.instance.quality.fps,
      options: const <SheetOption<int>>[
        SheetOption<int>(value: 30, label: '30 fps', description: 'Paling stabil & hemat baterai'),
        SheetOption<int>(value: 60, label: '60 fps', description: 'Lebih halus, khusus 720p'),
      ],
    );
    if (picked != null) AppSettings.instance.setFrameRate(picked);
  }

  Future<void> _pickAudio(BuildContext context) async {
    final AudioChoice? picked = await showChoiceSheet<AudioChoice>(
      context,
      title: 'Sumber Audio',
      selected: AppSettings.instance.audio,
      options: const <SheetOption<AudioChoice>>[
        SheetOption<AudioChoice>(value: AudioChoice.mic, label: 'Mic', description: 'Suara kamu lewat mikrofon'),
        SheetOption<AudioChoice>(value: AudioChoice.device, label: 'Suara HP', description: 'Suara dari perangkat'),
        SheetOption<AudioChoice>(value: AudioChoice.both, label: 'Keduanya', description: 'Mic + suara perangkat'),
      ],
    );
    if (picked != null) AppSettings.instance.setAudio(picked);
  }

  Future<void> _reset(BuildContext context) async {
    final bool confirmed = await showConfirmSheet(
      context,
      title: 'Reset pengaturan?',
      message: 'Kualitas, frame rate, audio dan mode anti lag kembali ke default.',
      confirmLabel: 'Reset',
    );
    if (confirmed) {
      await AppSettings.instance.reset();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan dikembalikan ke default')),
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
          animation: Listenable.merge(<Listenable>[AppSettings.instance, MediaLibrary.instance]),
          builder: (BuildContext context, Widget? _) {
            final AppSettings settings = AppSettings.instance;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
              children: <Widget>[
                const Text(
                  'Pengaturan',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Atur rekaman sesuai HP kamu',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Rekaman',
                  children: <Widget>[
                    _SettingsRow(
                      icon: Icons.hd_rounded,
                      title: 'Kualitas Video',
                      value: settings.quality.label,
                      onTap: () => _pickQuality(context),
                    ),
                    _SettingsRow(
                      icon: Icons.speed_rounded,
                      title: 'Frame Rate',
                      value: '${settings.quality.fps} fps',
                      onTap: () => _pickFrameRate(context),
                    ),
                    _SettingsRow(
                      icon: Icons.mic_rounded,
                      title: 'Audio',
                      value: settings.audio.label,
                      onTap: () => _pickAudio(context),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.blue,
                      secondary: _RowIcon(icon: Icons.bolt_rounded),
                      title: const Text(
                        'Mode Anti Lag',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                      subtitle: const Text(
                        'Kurangi beban saat merekam game',
                        style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
                      ),
                      value: settings.antiLag,
                      onChanged: settings.setAntiLag,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Penyimpanan',
                  children: <Widget>[
                    _SettingsRow(
                      icon: Icons.photo_library_rounded,
                      title: 'Galeri RecordDay',
                      value: '${MediaLibrary.instance.items.length} file • ${formatBytes(MediaLibrary.instance.totalBytes)}',
                      onTap: () => MediaLibrary.instance.refresh(),
                    ),
                    FutureBuilder<Directory>(
                      future: MediaLibrary.instance.mediaDirectory(),
                      builder: (BuildContext context, AsyncSnapshot<Directory> snapshot) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
                          child: Row(
                            children: <Widget>[
                              const _RowIcon(icon: Icons.folder_rounded),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  snapshot.data?.path ?? 'Menyiapkan folder...',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10, color: AppColors.inkSoft),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Izin',
                  children: <Widget>[
                    _SettingsRow(
                      icon: Icons.shield_moon_rounded,
                      title: 'Izin Aplikasi',
                      value: 'Kamera • Mic • Foto & Video',
                      onTap: () => AppPermissions.openSettings(),
                    ),
                    _SettingsRow(
                      icon: Icons.picture_in_picture_alt_rounded,
                      title: 'Panel Melayang',
                      value: 'Di atas game',
                      onTap: () => AppPermissions.requestOverlayPermission(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Optimasi HP',
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: <Color>[Color(0xFFEAF3FF), Color(0xFFF7FBFF)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Asus Zenfone Max Pro M2',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Snapdragon 660 • RAM 6GB • Baterai 5000mAh',
                            style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: const <Widget>[
                              _MiniTag(label: 'Default 1080p 30fps'),
                              _MiniTag(label: '8 Mbps'),
                              _MiniTag(label: 'Hardware encoder'),
                              _MiniTag(label: 'Anti panas'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Tentang RecordDay',
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: <Color>[Color(0xFF42A5F5), AppColors.darkBlue],
                            ),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(Icons.videocam_rounded, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'RecordDay',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.ink),
                              ),
                              Text(
                                'Versi 1.0.0 • Mau Rekam Apa Hari Ini?',
                                style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: const <Widget>[
                        _MiniTag(label: 'Tanpa Iklan'),
                        _MiniTag(label: 'Tanpa Watermark'),
                        _MiniTag(label: 'Tanpa Login'),
                        _MiniTag(label: 'Tanpa API Key'),
                        _MiniTag(label: 'Bahasa Indonesia'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Dibuat untuk anak muda Indonesia. Rekam layar, game, video dan foto dalam satu aplikasi.',
                      style: TextStyle(fontSize: 11, height: 1.5, color: AppColors.inkSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _reset(context),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Reset Pengaturan'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.inkSoft),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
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
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            _RowIcon(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
            ),
            Text(
              value,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.blue),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.sky,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 19, color: AppColors.blue),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft),
      ),
    );
  }
}
