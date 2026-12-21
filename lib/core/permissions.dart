import 'package:permission_handler/permission_handler.dart';

class AppPermissionStatus {
  const AppPermissionStatus({
    required this.camera,
    required this.microphone,
    required this.media,
    required this.notifications,
  });

  final bool camera;
  final bool microphone;
  final bool media;
  final bool notifications;

  bool get canRecord => camera && microphone;
  bool get canScreenRecord => true;
}

class AppPermissions {
  AppPermissions._();

  static const List<Permission> _all = <Permission>[
    Permission.camera,
    Permission.microphone,
    Permission.photos,
    Permission.videos,
    Permission.audio,
    Permission.notification,
    Permission.storage,
  ];

  static Future<AppPermissionStatus> requestAll() async {
    final Map<Permission, PermissionStatus> result = await _all.request();
    return _from(result);
  }

  static Future<AppPermissionStatus> check() async {
    final Map<Permission, PermissionStatus> result = <Permission, PermissionStatus>{};
    for (final Permission permission in _all) {
      result[permission] = await permission.status;
    }
    return _from(result);
  }

  static AppPermissionStatus _from(Map<Permission, PermissionStatus> result) {
    bool granted(Permission permission) => result[permission]?.isGranted ?? false;
    final bool media = granted(Permission.photos) ||
        granted(Permission.videos) ||
        granted(Permission.storage);
    return AppPermissionStatus(
      camera: granted(Permission.camera),
      microphone: granted(Permission.microphone),
      media: media,
      notifications: granted(Permission.notification),
    );
  }

  static Future<bool> openSettings() => openAppSettings();

  static Future<bool> microphoneGranted() => Permission.microphone.isGranted;

  /// Izin SYSTEM_ALERT_WINDOW untuk bubble melayang di atas game.
  static Future<bool> requestOverlayPermission() async {
    final PermissionStatus status = await Permission.systemAlertWindow.request();
    return status.isGranted;
  }

  static Future<bool> hasOverlayPermission() => Permission.systemAlertWindow.isGranted;
}
