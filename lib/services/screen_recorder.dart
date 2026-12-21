import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/settings.dart';
import '../models/media_item.dart';
import 'media_library.dart';
import 'platform_bridge.dart';

/// Rekam layar Android asli: MediaProjection + MediaRecorder di kode native
/// (MainActivity.kt). Timer di sini hanya untuk tampilan durasi.
class ScreenRecorder extends ChangeNotifier {
  ScreenRecorder._() {
    _events.setMethodCallHandler(_handleEvent);
  }

  static final ScreenRecorder instance = ScreenRecorder._();
  static const MethodChannel _events = MethodChannel('recordday/native_events');

  bool _recording = false;
  bool _paused = false;
  bool _busy = false;
  Duration _elapsed = Duration.zero;
  DateTime? _startedAt;
  Timer? _ticker;
  Completer<bool>? _startCompleter;

  bool get isRecording => _recording;
  bool get isPaused => _paused;
  bool get isBusy => _busy;
  bool get isActive => _recording;
  Duration get elapsed => _elapsed;

  Future<dynamic> _handleEvent(MethodCall call) async {
    if (call.method == 'recordingStarted') {
      final Completer<bool>? completer = _startCompleter;
      if (completer != null && !completer.isCompleted) completer.complete(true);
      return null;
    }
    if (call.method == 'recordingError') {
      final Completer<bool>? completer = _startCompleter;
      if (completer != null && !completer.isCompleted) completer.complete(false);
      _reset();
      return null;
    }
    if (call.method == 'recordingPaused') {
      _paused = true;
      notifyListeners();
      return null;
    }
    if (call.method == 'recordingResumed') {
      _paused = false;
      _startedAt = DateTime.now().subtract(_elapsed);
      notifyListeners();
      return null;
    }
    if (call.method == 'recordingStopped') {
      final Object? arguments = call.arguments;
      final Map<dynamic, dynamic>? args =
          arguments is Map ? arguments as Map<dynamic, dynamic> : null;
      final String? path = args?['path'] as String?;
      final int size = (args?['size'] as num?)?.toInt() ?? 0;
      _reset();
      if (path != null && path.isNotEmpty && size >= 100 * 1024) {
        await MediaLibrary.instance.importFile(path, isVideo: true);
      }
      return null;
    }
    return null;
  }

  Future<bool> start({required bool audio}) async {
    if (_busy || _recording) return false;
    _busy = true;
    notifyListeners();

    final VideoQuality quality = AppSettings.instance.quality;
    final Completer<bool> completer = Completer<bool>();
    _startCompleter = completer;

    bool granted = false;
    try {
      granted = await PlatformBridge.startScreenRecording(
        audio: audio,
        fps: quality.fps,
        bitrate: quality.bitrateMbps * 1000 * 1000,
        longSide: quality.height >= 1080 ? 1920 : 1280,
      ).timeout(const Duration(minutes: 2));
    } catch (_) {
      granted = false;
    }

    bool started = false;
    if (granted) {
      try {
        started = await completer.future.timeout(const Duration(seconds: 20));
      } catch (_) {
        started = false;
      }
    }
    _startCompleter = null;

    if (started) {
      _recording = true;
      _paused = false;
      _elapsed = Duration.zero;
      _startedAt = DateTime.now();
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
        final DateTime? startedAt = _startedAt;
        if (startedAt != null && !_paused) {
          _elapsed = DateTime.now().difference(startedAt);
          notifyListeners();
        }
      });
    }

    _busy = false;
    notifyListeners();
    return started;
  }

  Future<bool> pause() async {
    if (!_recording || _paused) return false;
    final bool ok = await PlatformBridge.pauseScreenRecording();
    if (ok) {
      _paused = true;
      notifyListeners();
    }
    return ok;
  }

  Future<bool> resume() async {
    if (!_recording || !_paused) return false;
    final bool ok = await PlatformBridge.resumeScreenRecording();
    if (ok) {
      _paused = false;
      _startedAt = DateTime.now().subtract(_elapsed);
      notifyListeners();
    }
    return ok;
  }

  Future<MediaItem?> stop() async {
    if (!_recording) return null;
    final Map<String, dynamic>? result = await PlatformBridge.stopScreenRecording();
    _reset();
    final String? path = result?['path'] as String?;
    final int size = (result?['size'] as num?)?.toInt() ?? 0;
    if (path == null || path.isEmpty || size < 100 * 1024) return null;
    return MediaLibrary.instance.importFile(path, isVideo: true);
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _recording = false;
    _paused = false;
    _elapsed = Duration.zero;
    _startedAt = null;
    notifyListeners();
  }
}
