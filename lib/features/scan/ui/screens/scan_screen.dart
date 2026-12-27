import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/scan/data/models/photo_recognition_model.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_cubit.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_notice_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_permission_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_sheets_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_window_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// `/scan`: the camera reads barcodes and warehouse labels.
///
/// Opened by the sale (adds each product, stays open), the catalog
/// (opens the first product found) or a barcode field (returns the first
/// code read). Closes with a [ScanOutcomeModel]:
/// what was scanned, the product to open, or "بحث بالاسم". Back and the
/// close button keep what was already scanned.
class ScanScreen extends StatelessWidget {
  const new({required this.request, super.key});

  final ScanRequestModel request;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => sl<CameraPermissionCubit>()..check().ignore(),
      ),
      BlocProvider(create: (_) => sl<BarcodeScanCubit>(param1: request)),
    ],
    child: BlocListener<BarcodeScanCubit, BarcodeScanState>(
      listenWhen: (_, s) => s is BarcodeScanDone,
      listener: (context, s) => context.pop((s as BarcodeScanDone).outcome),
      child: const _ScanView(),
    ),
  );
}

class _ScanView extends StatefulWidget {
  const new();

  @override
  State<_ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<_ScanView> {
  final _control = ScannerControl();
  late final AppLifecycleListener _lifecycle;
  bool _torch = false;

  @override
  void initState() {
    super.initState();
    // Back from the system settings: the permission may have changed.
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<CameraPermissionCubit>().check().ignore(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onNotice(BuildContext context, BarcodeScanState s) async {
    final cubit = context.read<BarcodeScanCubit>();
    if (s case BarcodeScanScanning(notice: ScanNoticeUnknown(:final code))) {
      final choice = await showUnknownCodeSheet(context, code: code.value);
      switch (choice) {
        case UnknownCodeChoice.searchByName:
          cubit.searchByName();
        case UnknownCodeChoice.scanAgain:
          cubit.resume();
      }
    }
  }

  /// "لا يوجد رمز؟ صوّر المنتج": the scanner lets go of the camera while
  /// the photo screen uses it. A confirmed product is handled like a
  /// scanned one.
  Future<void> _photo() async {
    final cubit = context.read<BarcodeScanCubit>();
    final s = cubit.state;
    if (s is! BarcodeScanScanning || s.busy) return;
    await _control.pause();
    if (!mounted) return;
    final outcome = await context.pushNamed<PhotoOutcomeModel>(
      Routes.scanPhotoName,
      extra: cubit.request,
    );
    if (!mounted) return;
    if (outcome?.searchByName ?? false) {
      cubit.searchByName();
      return;
    }
    await _control.resume();
    if (outcome?.product case final product?) cubit.onPicked(product);
  }

  Future<void> _typeCode() async {
    final cubit = context.read<BarcodeScanCubit>();
    final text = await showTypeCodeSheet(context);
    if (text != null) await cubit.onCode(text, typed: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final permission = context.watch<CameraPermissionCubit>().state;
    final scan = context.read<BarcodeScanCubit>();
    final granted = permission is CameraPermissionGranted;
    return PopScope(
      canPop: false,
      // Back keeps what was scanned: the cubit closes with it.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) scan.finish();
      },
      child: BlocListener<BarcodeScanCubit, BarcodeScanState>(
        listenWhen: (a, b) =>
            b is BarcodeScanScanning &&
            b.notice is ScanNoticeUnknown &&
            (a is! BarcodeScanScanning || a.notice != b.notice),
        listener: (context, s) => unawaited(_onNotice(context, s)),
        child: Scaffold(
          backgroundColor: granted ? colors.navBackground : null,
          appBar: AppBar(
            backgroundColor: granted ? colors.navBackground : null,
            foregroundColor: granted ? colors.navForeground : null,
            title: Text(
              l10n.scanTitle,
              style: granted
                  ? context.typo.title.copyWith(color: colors.navForeground)
                  : null,
            ),
            leading: IconButton(
              tooltip: l10n.close,
              icon: const Icon(Icons.close_rounded),
              onPressed: scan.finish,
            ),
            actions: [
              if (granted)
                IconButton(
                  tooltip: _torch ? l10n.scanTorchOff : l10n.scanTorchOn,
                  isSelected: _torch,
                  icon: const Icon(Icons.flash_off_rounded),
                  selectedIcon: const Icon(Icons.flash_on_rounded),
                  onPressed: () => setState(() => _torch = !_torch),
                ),
            ],
          ),
          body: switch (permission) {
            CameraPermissionChecking() => const SizedBox.expand(),
            CameraPermissionExplain() => _permission(
              ScanPermissionKind.explain,
            ),
            CameraPermissionDenied() => _permission(ScanPermissionKind.denied),
            CameraPermissionBlocked() => _permission(
              ScanPermissionKind.blocked,
            ),
            CameraPermissionGranted() => Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      sl<ScannerViewFactory>().build(
                        onCode: (code) => scan.onCode(code).ignore(),
                        torch: _torch,
                        control: _control,
                      ),
                      ScanWindowWidget(
                        hint: scan.request.purpose == ScanPurpose.barcode
                            ? l10n.scanBarcodeHint
                            : l10n.scanHint,
                      ),
                    ],
                  ),
                ),
                _Panel(
                  onTypeCode: () => unawaited(_typeCode()),
                  onPhoto: () => unawaited(_photo()),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }

  Widget _permission(ScanPermissionKind kind) {
    final permission = context.read<CameraPermissionCubit>();
    final scan = context.read<BarcodeScanCubit>();
    if (scan.request.purpose == ScanPurpose.barcode) {
      return ScanPermissionWidget.barcode(
        kind: kind,
        onAllow: () => permission.request().ignore(),
        onOpenSettings: () => permission.openSettings().ignore(),
        onTypeBarcode: scan.finish,
      );
    }
    return ScanPermissionWidget(
      kind: kind,
      onAllow: () => permission.request().ignore(),
      onOpenSettings: () => permission.openSettings().ignore(),
      onSearchByName: scan.searchByName,
    );
  }
}

/// Under the camera: the last notice, the sale's running count with
/// "تم", and typing the code by hand.
class _Panel extends StatelessWidget {
  const new({required this.onTypeCode, required this.onPhoto});

  final VoidCallback onTypeCode;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final cubit = context.read<BarcodeScanCubit>();
    final state = context.watch<BarcodeScanCubit>().state;
    if (state is! BarcodeScanScanning) return const SizedBox.shrink();
    final sale = state.purpose == ScanPurpose.sale;
    final field = state.purpose == ScanPurpose.barcode;
    final count = state.lines.fold<int>(0, (sum, l) => sum + l.quantity);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.sheetTop,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(KSpacing.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.notice case final notice?
                  when notice is! ScanNoticeUnknown) ...[
                ScanNoticeWidget(
                  notice: notice,
                  onRetry: () => cubit.retry().ignore(),
                ),
                const SizedBox(height: KSpacing.s12),
              ],
              if (sale) ...[
                Text(
                  l10n.scanAddedCount(count),
                  style: context.typo.bodyStrong.copyWith(color: colors.ink),
                ),
                const SizedBox(height: KSpacing.s12),
              ],
              AppButton(
                label: field ? l10n.barcodeTypeByHand : l10n.scanTypeCode,
                icon: Icons.keyboard_rounded,
                variant: AppButtonVariant.secondary,
                // A barcode field is behind this screen: back to it.
                onPressed: state.busy
                    ? null
                    : field
                    ? cubit.finish
                    : onTypeCode,
                expand: true,
              ),
              if (!field) ...[
                const SizedBox(height: KSpacing.s8),
                AppButton(
                  label: l10n.scanNoCode,
                  icon: Icons.photo_camera_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: state.busy ? null : onPhoto,
                  expand: true,
                ),
              ],
              if (sale) ...[
                const SizedBox(height: KSpacing.s8),
                AppButton(
                  label: l10n.scanDone,
                  onPressed: cubit.finish,
                  expand: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
