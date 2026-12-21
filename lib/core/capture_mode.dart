import 'package:flutter/material.dart';

/// Empat mode utama RecordDay.
enum CaptureMode {
  photo('Foto', Icons.photo_camera_rounded, Color(0xFFEAF3FF), Color(0xFF2196F3)),
  video('Rekam Video', Icons.videocam_rounded, Color(0xFFFFEFE9), Color(0xFFFF7A59)),
  screen('Rekam Layar', Icons.smartphone_rounded, Color(0xFFF0ECFF), Color(0xFF8B6BFF)),
  game('Rekam Game', Icons.sports_esports_rounded, Color(0xFFE7F8F0), Color(0xFF2BB673));

  const CaptureMode(this.label, this.icon, this.tint, this.accent);

  final String label;
  final IconData icon;
  final Color tint;
  final Color accent;

  bool get isCamera => this == CaptureMode.photo || this == CaptureMode.video;
}

/// Game yang didukung mode Rekam Game.
enum SupportedGame {
  mobileLegends('Mobile Legends', 'ML', 'com.mobile.legends', Color(0xFF1565C0)),
  freeFire('Free Fire', 'FF', 'com.dts.freefireth', Color(0xFFFF6B35)),
  pubgMobile('PUBG Mobile', 'PUBG', 'com.tencent.ig', Color(0xFFF2A900));

  const SupportedGame(this.label, this.shortLabel, this.packageName, this.color);

  final String label;
  final String shortLabel;
  final String packageName;
  final Color color;
}
