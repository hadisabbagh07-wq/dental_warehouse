import 'package:permission_handler/permission_handler.dart';

/// Where the camera permission stands, as the scan screens need it.
enum CameraAccess {
  granted,

  /// Not granted yet, and the system will still ask (never asked, or
  /// refused once).
  askable,

  /// Refused for good, or blocked by the device (parental controls): only
  /// the system settings can change it.
  blocked,
}

/// The camera permission, behind an interface so screens and tests never
/// touch the platform plugin (CLAUDE.md §9: asked in context, with an
/// Arabic explanation first, denial handled).
abstract interface class CameraPermissionService {
  Future<CameraAccess> status();

  /// Shows the system prompt (when it still can) and returns the result.
  Future<CameraAccess> request();

  /// Opens this app's page in the system settings. False when it could not.
  Future<bool> openSettings();
}

/// [CameraPermissionService] over `permission_handler`.
final class DeviceCameraPermission implements CameraPermissionService {
  const new();

  static CameraAccess _of(PermissionStatus status) => switch (status) {
    PermissionStatus.granted ||
    PermissionStatus.limited => CameraAccess.granted,
    PermissionStatus.permanentlyDenied ||
    PermissionStatus.restricted => CameraAccess.blocked,
    PermissionStatus.denied ||
    PermissionStatus.provisional => CameraAccess.askable,
  };

  @override
  Future<CameraAccess> status() async => _of(await Permission.camera.status);

  @override
  Future<CameraAccess> request() async =>
      _of(await Permission.camera.request());

  @override
  Future<bool> openSettings() => openAppSettings();
}
