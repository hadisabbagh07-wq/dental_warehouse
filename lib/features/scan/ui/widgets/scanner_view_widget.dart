import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Lets the scan screen release the camera while another screen (the
/// photo camera) needs it. The view attaches once it is built.
final class ScannerControl {
  Future<void> Function()? _pause;
  Future<void> Function()? _resume;

  void attach({
    required Future<void> Function() pause,
    required Future<void> Function() resume,
  }) {
    _pause = pause;
    _resume = resume;
  }

  void detach() => _pause = _resume = null;

  /// Stops the camera; completes once it is released.
  Future<void> pause() async => await _pause?.call();

  Future<void> resume() async => await _resume?.call();
}

/// Builds the live camera behind the scan screen. An interface so tests
/// and goldens use a still stand-in: no camera runs in CI.
abstract interface class ScannerViewFactory {
  /// [onCode] gets every barcode text read. [torch] turns the flash on.
  Widget build({
    required ValueChanged<String> onCode,
    required bool torch,
    required ScannerControl control,
  });
}

/// [ScannerViewFactory] over `mobile_scanner`: the formats on dental
/// boxes (EAN/UPC, Code 128, GS1 DataMatrix) and the warehouse's Code 128
/// labels. The plugin stops the camera when the app goes to the
/// background and starts it again on return.
final class MobileScannerViewFactory implements ScannerViewFactory {
  const new();

  @override
  Widget build({
    required ValueChanged<String> onCode,
    required bool torch,
    required ScannerControl control,
  }) => _MobileScannerView(onCode: onCode, torch: torch, control: control);
}

class _MobileScannerView extends StatefulWidget {
  const new({required this.onCode, required this.torch, required this.control});

  final ValueChanged<String> onCode;
  final bool torch;
  final ScannerControl control;

  @override
  State<_MobileScannerView> createState() => _MobileScannerViewState();
}

class _MobileScannerViewState extends State<_MobileScannerView> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.dataMatrix,
    ],
  );

  @override
  void initState() {
    super.initState();
    widget.control.attach(pause: _controller.stop, resume: _controller.start);
  }

  @override
  void didUpdateWidget(_MobileScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.torch != widget.torch) _controller.toggleTorch().ignore();
  }

  @override
  void dispose() {
    widget.control.detach();
    _controller.dispose().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controller,
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final text = barcode.rawValue;
        if (text != null && text.trim().isNotEmpty) widget.onCode(text);
      }
    },
    errorBuilder: (context, error) =>
        ScanCameraErrorWidget(onRetry: () => _controller.start().ignore()),
  );
}

/// The camera could not start (busy, missing, or refused inside the
/// plugin).
class ScanCameraErrorWidget extends StatelessWidget {
  const new({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return ColoredBox(
      color: colors.navBackground,
      child: Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(KSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography_outlined,
                size: KSpacing.minTouchTarget,
                color: colors.navForegroundMuted,
              ),
              const SizedBox(height: KSpacing.s12),
              Text(
                l10n.cameraErrorTitle,
                textAlign: TextAlign.center,
                style: typo.title.copyWith(color: colors.navForeground),
              ),
              const SizedBox(height: KSpacing.s8),
              Text(
                l10n.cameraErrorMessage,
                textAlign: TextAlign.center,
                style: typo.body.copyWith(color: colors.navForegroundMuted),
              ),
              const SizedBox(height: KSpacing.s16),
              AppButton(label: l10n.retry, onPressed: onRetry),
            ],
          ),
        ),
      ),
    );
  }
}
