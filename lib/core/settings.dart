import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'capture_mode.dart';

/// Kualitas rekaman. Default 1080p 30fps 8 Mbps - aman untuk Snapdragon 660.
enum VideoQuality {
  p720x30('720p 30fps', 720, 30, 6),
  p1080x30('1080p 30fps', 1080, 30, 8),
  p720x60('720p 60fps', 720, 60, 8);

  const VideoQuality(this.label, this.height, this.fps, this.bitrateMbps);

  final String label;
  final int height;
  final int fps;
  final int bitrateMbps;

  String get shortLabel => '${height}p';
}

enum AudioChoice {
  mic('Mic'),
  device('Suara HP'),
  both('Keduanya');

  const AudioChoice(this.label);

  final String label;

  bool get useMic => this == AudioChoice.mic || this == AudioChoice.both;
  bool get useDeviceAudio => this == AudioChoice.device || this == AudioChoice.both;
}

class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  static const String _kQuality = 'quality';
  static const String _kAudio = 'audio';
  static const String _kAntiLag = 'anti_lag';
  static const String _kLastMode = 'last_mode';
  static const String _kPrompted = 'permission_prompted';

  SharedPreferences? _prefs;

  VideoQuality quality = VideoQuality.p1080x30;
  AudioChoice audio = AudioChoice.both;
  bool antiLag = true;
  CaptureMode lastMode = CaptureMode.screen;
  bool permissionPrompted = false;

  bool get isLoaded => _prefs != null;

  Future<void> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    quality = VideoQuality.values.firstWhere(
      (VideoQuality value) => value.name == prefs.getString(_kQuality),
      orElse: () => VideoQuality.p1080x30,
    );
    audio = AudioChoice.values.firstWhere(
      (AudioChoice value) => value.name == prefs.getString(_kAudio),
      orElse: () => AudioChoice.both,
    );
    antiLag = prefs.getBool(_kAntiLag) ?? true;
    lastMode = CaptureMode.values.firstWhere(
      (CaptureMode value) => value.name == prefs.getString(_kLastMode),
      orElse: () => CaptureMode.screen,
    );
    permissionPrompted = prefs.getBool(_kPrompted) ?? false;
    notifyListeners();
  }

  void setQuality(VideoQuality value) {
    quality = value;
    notifyListeners();
    _prefs?.setString(_kQuality, value.name);
  }

  void setFrameRate(int fps) {
    if (fps >= 60) {
      setQuality(VideoQuality.p720x60);
    } else {
      setQuality(quality.height >= 1080 ? VideoQuality.p1080x30 : VideoQuality.p720x30);
    }
  }

  void setAudio(AudioChoice value) {
    audio = value;
    notifyListeners();
    _prefs?.setString(_kAudio, value.name);
  }

  void setAntiLag(bool value) {
    antiLag = value;
    notifyListeners();
    _prefs?.setBool(_kAntiLag, value);
  }

  void setLastMode(CaptureMode value) {
    lastMode = value;
    notifyListeners();
    _prefs?.setString(_kLastMode, value.name);
  }

  void markPermissionPrompted() {
    permissionPrompted = true;
    notifyListeners();
    _prefs?.setBool(_kPrompted, true);
  }

  Future<void> reset() async {
    quality = VideoQuality.p1080x30;
    audio = AudioChoice.both;
    antiLag = true;
    lastMode = CaptureMode.screen;
    notifyListeners();
    final SharedPreferences? prefs = _prefs;
    if (prefs != null) {
      await prefs.remove(_kQuality);
      await prefs.remove(_kAudio);
      await prefs.remove(_kAntiLag);
      await prefs.remove(_kLastMode);
    }
  }
}
