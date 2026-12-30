import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/box_text_sheet.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/state_layout.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_cubit.dart';
import 'package:dental_warehouse/features/scan/providers/photo_recognition/photo_recognition_cubit.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_candidate_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_permission_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_window_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// `/scan/photo`: recognize a product without a barcode from a photo.
///
/// Take a photo, see up to 5 products with how sure each match is, tap
/// the right one and confirm. Nothing is chosen for the worker. Closes
/// with a `PhotoOutcomeModel` (the product, or "بحث بالاسم"); the close
/// button and back return nothing.
class PhotoRecognitionScreen extends StatelessWidget {
  const new({required this.request, super.key});

  final ScanRequestModel request;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => sl<CameraPermissionCubit>()..check().ignore(),
      ),
      BlocProvider(create: (_) => sl<PhotoRecognitionCubit>()),
    ],
    child: BlocListener<PhotoRecognitionCubit, PhotoRecognitionState>(
      listenWhen: (_, s) => s is PhotoRecognitionDone,
      listener: (context, s) =>
          context.pop((s as PhotoRecognitionDone).outcome),
      child: _PhotoView(purpose: request.purpose),
    ),
  );
}

class _PhotoView extends StatefulWidget {
  const new({required this.purpose});

  final ScanPurpose purpose;

  @override
  State<_PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<_PhotoView> {
  final _shutter = PhotoShutter();
  late final AppLifecycleListener _lifecycle;
  bool _torch = false;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<CameraPermissionCubit>().check().ignore(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final cubit = context.read<PhotoRecognitionCubit>();
    setState(() => _capturing = true);
    String? path;
    try {
      path = await _shutter.take();
      // Camera plugins throw platform errors of several types.
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      path = null;
    }
    if (!mounted) return;
    setState(() {
      _capturing = false;
      _torch = false;
    });
    if (path == null) {
      cubit.captureFailed();
    } else {
      unawaited(cubit.analyse(path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final permission = context.watch<CameraPermissionCubit>().state;
    final state = context.watch<PhotoRecognitionCubit>().state;
    final live =
        permission is CameraPermissionGranted &&
        state is PhotoRecognitionCamera;
    return Scaffold(
      backgroundColor: live ? colors.navBackground : null,
      appBar: AppBar(
        backgroundColor: live ? colors.navBackground : null,
        foregroundColor: live ? colors.navForeground : null,
        title: Text(
          l10n.photoTitle,
          style: live
              ? context.typo.title.copyWith(color: colors.navForeground)
              : null,
        ),
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (live)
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
        CameraPermissionExplain() => _permission(ScanPermissionKind.explain),
        CameraPermissionDenied() => _permission(ScanPermissionKind.denied),
        CameraPermissionBlocked() => _permission(ScanPermissionKind.blocked),
        CameraPermissionGranted() => switch (state) {
          PhotoRecognitionCamera(:final captureFailed) => _Camera(
            shutter: _shutter,
            torch: _torch,
            capturing: _capturing,
            captureFailed: captureFailed,
            onTake: () => unawaited(_take()),
          ),
          PhotoRecognitionAnalysing() => const _Analysing(),
          PhotoRecognitionResults() => _Results(
            state: state,
            purpose: widget.purpose,
          ),
          PhotoRecognitionEmpty(:final failed) => _Outcome(
            icon: Icons.image_search_rounded,
            warn: false,
            title: l10n.photoEmptyTitle,
            message: failed.contains(RecognitionSource.similarity)
                ? l10n.photoEmptyOfflineMessage
                : l10n.photoEmptyMessage,
          ),
          PhotoRecognitionFailure() => _Outcome(
            icon: Icons.error_outline_rounded,
            warn: true,
            title: l10n.photoFailedTitle,
            message: l10n.photoFailedMessage,
          ),
          // Closing: keep the last frame quiet.
          PhotoRecognitionDone() => const SizedBox.expand(),
        },
      },
    );
  }

  Widget _permission(ScanPermissionKind kind) {
    final permission = context.read<CameraPermissionCubit>();
    return ScanPermissionWidget(
      kind: kind,
      onAllow: () => permission.request().ignore(),
      onOpenSettings: () => permission.openSettings().ignore(),
      onSearchByName: context.read<PhotoRecognitionCubit>().searchByName,
    );
  }
}

/// The live camera with a box-shaped window, and the shutter.
class _Camera extends StatelessWidget {
  const new({
    required this.shutter,
    required this.torch,
    required this.capturing,
    required this.captureFailed,
    required this.onTake,
  });

  final PhotoShutter shutter;
  final bool torch;
  final bool capturing;
  final bool captureFailed;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              sl<PhotoCameraViewFactory>().build(
                shutter: shutter,
                torch: torch,
              ),
              ScanWindowWidget(hint: l10n.photoHint, heightFactor: .8),
            ],
          ),
        ),
        _BottomPanel(
          children: [
            if (captureFailed) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.photoCaptureFailed,
                  style: context.typo.body.copyWith(color: colors.onDangerTint),
                ),
              ),
              const SizedBox(height: KSpacing.s12),
            ],
            AppButton(
              label: l10n.photoTake,
              icon: Icons.photo_camera_rounded,
              onPressed: capturing ? null : onTake,
              expand: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _Analysing extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsetsDirectional.all(KSpacing.s16),
    children: [
      Text(
        context.l10n.photoAnalysing,
        style: context.typo.title.copyWith(color: context.colors.ink),
      ),
      const SizedBox(height: KSpacing.s16),
      const LoadingSkeleton(count: 3),
    ],
  );
}

/// The candidates, the choice and the confirm button.
class _Results extends StatelessWidget {
  const new({required this.state, required this.purpose});

  final PhotoRecognitionResults state;
  final ScanPurpose purpose;

  /// After a weak match an admin may first link the box's text to the
  /// product, so the next photo is sure.
  Future<void> _confirm(BuildContext context) async {
    final cubit = context.read<PhotoRecognitionCubit>();
    final product = state.candidates
        .firstWhere((c) => c.product.id == state.selected)
        .product;
    await offerBoxTextLink(
      context,
      productId: product.id,
      productName: product.name,
      lines: cubit.linesToLink,
      known: product.recognitionTexts,
    );
    if (!cubit.isClosed) cubit.confirm();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PhotoRecognitionCubit>();
    final failed = state.failed;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            children: [
              if (failed.isNotEmpty) ...[
                StatusBanner.notice(
                  message: failed.contains(RecognitionSource.similarity)
                      ? l10n.photoDeviceOnly
                      : l10n.photoPartial,
                ),
                const SizedBox(height: KSpacing.s16),
              ],
              Text(
                l10n.photoPickTitle,
                style: typo.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                l10n.photoPickHint,
                style: typo.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: KSpacing.s16),
              for (final c in state.candidates) ...[
                PhotoCandidateWidget(
                  candidate: c,
                  selected: c.product.id == state.selected,
                  onTap: () => cubit.select(c.product.id),
                ),
                const SizedBox(height: KSpacing.s12),
              ],
              AppButton(
                label: l10n.photoNoneOfThese,
                icon: Icons.search_rounded,
                variant: AppButtonVariant.ghost,
                onPressed: cubit.searchByName,
                expand: true,
              ),
            ],
          ),
        ),
        _BottomPanel(
          children: [
            AppButton(
              label: purpose == ScanPurpose.sale
                  ? l10n.photoAddToSale
                  : l10n.photoOpenProduct,
              onPressed: state.selected == null
                  ? null
                  : () => unawaited(_confirm(context)),
              expand: true,
            ),
            const SizedBox(height: KSpacing.s8),
            AppButton(
              label: l10n.photoRetake,
              icon: Icons.photo_camera_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: cubit.retake,
              expand: true,
            ),
          ],
        ),
      ],
    );
  }
}

/// Nothing matched, or recognition failed: take another photo or search
/// by name.
class _Outcome extends StatelessWidget {
  const new({
    required this.icon,
    required this.warn,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final bool warn;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final cubit = context.read<PhotoRecognitionCubit>();
    return CenteredScroll(
      child: Semantics(
        liveRegion: true,
        child: StateLayout(
          icon: icon,
          iconColor: warn ? colors.onDangerTint : colors.primaryStrong,
          iconBackground: warn ? colors.dangerTint : colors.primaryTint,
          title: title,
          message: message,
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(
                label: l10n.photoRetake,
                icon: Icons.photo_camera_outlined,
                onPressed: cubit.retake,
                expand: true,
              ),
              const SizedBox(height: KSpacing.s8),
              AppButton(
                label: l10n.scanSearchByName,
                icon: Icons.search_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: cubit.searchByName,
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: KRadii.sheetTop,
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}
