import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_screen_recording/flutter_screen_recording.dart';

import '../models/media_item.dart';
import 'media_library.dart';

/// Pembungkus flutter_screen_recording + timer + penyimpanan otomatis.
///
/// Catatan: plugin tidak menyediakan pause asli. Tombol Jeda menghentikan
/// segmen sekarang (langsung disimpan) dan Lanjut memulai segmen baru.
class ScreenRecorder extends ChangeNotifier {
  ScreenRecorder._();

  static final ScreenRecorder instance = ScreenRecorder._();

  bool _recording = false;
  bool _paused = false;
  bool _busy = false;
  bool _audio = true;
  int _segments = 0;
  DateTime? _startedAt;
  Duration _elapsed = Duration.zero;
  Timer? _ticker;

  bool get isRecording => _recording;
  bool get isPaused => _paused;
  bool get isBusy => _busy;
  bool get hasAudio => _audio;
  int get segments => _segments;
  Duration get elapsed => _elapsed;
  bool get isActive => _recording || _paused;

  Future<bool> start({required bool audio}) async {
    if (_busy || _recording) return false;
    _busy = true;
    notifyListeners();

    bool started = false;
    try {
      final String name = 'RecordDay_${DateTime.now().millisecondsSinceEpoch}';
      if (audio) {
        started = await FlutterScreenRecording.startRecordScreenAndAudio(
          name,
          titleNotification: 'RecordDay',
          messageNotification: 'Sedang merekam layar...',
        );
      } else {
        started = await FlutterScreenRecording.startRecordScreen(
          name,
          titleNotification: 'RecordDay',
          messageNotification: 'Sedang merekam layar...',
        );
      }
    } catch (_) {
      started = false;
    }

    if (started) {
      _recording = true;
      _paused = false;
      _audio = audio;
      _segments += 1;
      _startedAt = DateTime.now();
      _elapsed = Duration.zero;
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
        final DateTime? startedAt = _startedAt;
        if (startedAt != null) {
          _elapsed = DateTime.now().difference(startedAt);
          notifyListeners();
        }
      });
    }

    _busy = false;
    notifyListeners();
    return started;
  }

  Future<MediaItem?> stop() async {
    if (!_recording) return null;
    _ticker?.cancel();
    _ticker = null;

    String path = '';
    try {
      path = await FlutterScreenRecording.stopRecordScreen;
    } catch (_) {
      path = '';
    }

    _recording = false;
    _paused = false;
    _startedAt = null;
    _elapsed = Duration.zero;
    _segments = 0;
    notifyListeners();

    if (path.isEmpty) return null;
    return MediaLibrary.instance.importFile(path, isVideo: true);
  }

  /// Hentikan segmen sekarang dan simpan. UI menampilkan tombol "Lanjut".
  Future<MediaItem?> pauseSegment() async {
    if (!_recording) return null;
    final MediaItem? saved = await stop();
    _paused = true;
    notifyListeners();
    return saved;
  }

  Future<bool> resumeSegment() async {
    if (_recording) return false;
    return start(audio: _audio);
  }
}
