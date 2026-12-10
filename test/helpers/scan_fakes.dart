import 'dart:async';

import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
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

  /// Pauses and resumes asked by the screen, in order.
  final List<String> calls = [];

  @override
  Widget build({
    required ValueChanged<String> onCode,
    required bool torch,
    required ScannerControl control,
  }) {
    _onCode = onCode;
    this.torch = torch;
    control.attach(
      pause: () async => calls.add('pause'),
      resume: () async => calls.add('resume'),
    );
    return Builder(
      builder: (context) => ColoredBox(color: context.colors.navBackground),
    );
  }
}

/// A still "photo camera": taking a photo answers the next photo path, or fails
/// when [fail] is set.
final class FakePhotoCameraViewFactory implements PhotoCameraViewFactory {
  bool fail = false;
  bool torch = false;
  int taken = 0;

  @override
  Widget build({required PhotoShutter shutter, required bool torch}) {
    this.torch = torch;
    shutter.attach(() async {
      if (fail) throw StateError('camera failed');
      taken++;
      return '/fake/photo-$taken.jpg';
    });
    return Builder(
      builder: (context) => ColoredBox(color: context.colors.navBackground),
    );
  }
}

/// On-device text reading: answers [text] (or fails when [fail]).
final class FakePhotoTextReader implements PhotoTextReader {
  String text = '';
  bool fail = false;
  final List<String> paths = [];

  /// When set, reading waits for it (to show "analysing").
  Completer<void>? gate;

  @override
  Future<String> read(String path) async {
    paths.add(path);
    if (gate case final g?) await g.future;
    if (fail) throw StateError('ocr failed');
    return text;
  }
}

/// Barcodes on the photo: answers [codes] (or fails when [fail]).
final class FakePhotoBarcodeReader implements PhotoBarcodeReader {
  List<String> codes = const [];
  bool fail = false;

  @override
  Future<List<String>> read(String path) async {
    if (fail) throw StateError('barcode reader failed');
    return codes;
  }
}

/// Photo files without a disk: records what was shrunk and deleted.
final class FakePhotoFiles implements PhotoFiles {
  final List<String> shrunk = [];
  final List<String> deleted = [];

  @override
  Future<String> shrink(String path) async {
    shrunk.add(path);
    return '${path}_1024.jpg';
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);
}
