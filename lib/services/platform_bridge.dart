import 'package:flutter/services.dart';

/// Jembatan ke kode native Android (MainActivity.kt).
/// Semua operasi berat (simpan ke galeri, thumbnail, potong video) dikerjakan native.
class PlatformBridge {
  PlatformBridge._();

  static const MethodChannel _channel = MethodChannel('recordday/native');

  static Future<String?> saveToGallery(String path, {required bool isVideo}) async {
    try {
      return await _channel.invokeMethod<String>('saveToGallery', <String, dynamic>{
        'path': path,
        'isVideo': isVideo,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> videoInfo(String path) async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('videoInfo', <String, dynamic>{
        'path': path,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<String?> videoThumbnail(String path) async {
    try {
      return await _channel.invokeMethod<String>('videoThumbnail', <String, dynamic>{
        'path': path,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Potong video (dan ubah kecepatan) tanpa encode ulang.
  static Future<String?> exportVideo({
    required String inputPath,
    required String outputPath,
    required int startMs,
    required int endMs,
    required double speed,
  }) async {
    try {
      return await _channel.invokeMethod<String>('exportVideo', <String, dynamic>{
        'inputPath': inputPath,
        'outputPath': outputPath,
        'startMs': startMs,
        'endMs': endMs,
        'speed': speed,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<double?> batteryTemperature() async {
    try {
      return await _channel.invokeMethod<double>('batteryTemperature');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> killBackgroundApps() async {
    try {
      return await _channel.invokeMethod<bool>('killBackgroundApps') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> openApp(String packageName) async {
    try {
      return await _channel.invokeMethod<bool>('openApp', <String, dynamic>{
        'packageName': packageName,
      }) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
