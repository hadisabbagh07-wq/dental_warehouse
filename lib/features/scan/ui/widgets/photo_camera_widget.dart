import 'dart:async';

import 'package:camera/camera.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the photo screen take a picture from whatever camera view is
/// showing. The view attaches once its camera is ready.
final class PhotoShutter {
  Future<String> Function()? _take;

  // A method, not a setter: it pairs with [detach].
  // ignore: use_setters_to_change_properties
  void attach(Future<String> Function() take) => _take = take;

  void detach() => _take = null;

  /// The path of the new photo; null when no camera is ready. Throws
  /// when the camera fails.
  Future<String?> take() async {
    final take = _take;
    return take == null ? null : await take();
  }
}

/// Builds the camera view of the photo screen. An interface so tests and
/// goldens use a still stand-in: no camera runs in CI.
abstract interface class PhotoCameraViewFactory {
  Widget build({required PhotoShutter shutter, required bool torch});
}

/// [PhotoCameraViewFactory] over the `camera` plugin: the back camera,
/// no audio, 1080p stills (sharp enough to read small print; the upload
/// is shrunk to 1024 px). The camera is released when the app goes to
/// the background and opened again on return.
final class DevicePhotoCameraViewFactory implements PhotoCameraViewFactory {
  const new();

  @override
  Widget build({required PhotoShutter shutter, required bool torch}) =>
      _DevicePhotoCamera(shutter: shutter, torch: torch);
}

class _DevicePhotoCamera extends StatefulWidget {
  const new({required this.shutter, required this.torch});

  final PhotoShutter shutter;
  final bool torch;

  @override
  State<_DevicePhotoCamera> createState() => _DevicePhotoCameraState();
}

class _DevicePhotoCameraState extends State<_DevicePhotoCamera>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        unawaited(_release());
      case AppLifecycleState.resumed when _controller == null:
        unawaited(_open());
      case _:
        break;
    }
  }

  @override
  void didUpdateWidget(_DevicePhotoCamera oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.torch != widget.torch) unawaited(_applyTorch());
  }

  Future<void> _open() async {
    setState(() => _failed = false);
    try {
      final cameras = await availableCameras();
      final back =
          cameras
              .where((c) => c.lensDirection == CameraLensDirection.back)
              .firstOrNull ??
          cameras.firstOrNull;
      if (back == null) throw CameraException('no_camera', null);
      final controller = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await _applyTorch();
      widget.shutter.attach(() async => (await controller.takePicture()).path);
      setState(() {});
    } on CameraException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _applyTorch() async {
    try {
      await _controller?.setFlashMode(
        widget.torch ? FlashMode.torch : FlashMode.off,
      );
    } on CameraException {
      // No flash on this phone: the button just does nothing.
    }
  }

  Future<void> _release() async {
    widget.shutter.detach();
    final controller = _controller;
    _controller = null;
    if (mounted) setState(() {});
    await controller?.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.shutter.detach();
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return ScanCameraErrorWidget(onRetry: () => unawaited(_open()));
    }
    final controller = _controller;
    final size = controller?.value.previewSize;
    if (controller == null || size == null) return const SizedBox.expand();
    // The preview size is landscape; the screen is portrait.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
