import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter/widgets.dart';

/// The camera permission without a device: starts at [access], and
/// [request] answers [answer].
final class FakeCameraPermission implements CameraPermissionService {
  new({this.access = CameraAccess.granted, this.answer = CameraAccess.granted});

  CameraAccess access;
  CameraAccess answer;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<CameraAccess> status() async => access;

  @override
  Future<CameraAccess> request() async {
    requests++;
    return access = answer;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

/// A still "camera" for tests and goldens: a dark area, and [read] plays
/// a barcode in front of it.
final class FakeScannerViewFactory implements ScannerViewFactory {
  ValueChanged<String>? _onCode;
  bool torch = false;

  void read(String code) => _onCode?.call(code);

  @override
  Widget build({required ValueChanged<String> onCode, required bool torch}) {
    _onCode = onCode;
    this.torch = torch;
    return Builder(
      builder: (context) => ColoredBox(color: context.colors.navBackground),
    );
  }
}
