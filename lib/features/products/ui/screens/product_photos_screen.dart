import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_image_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/product_photos/product_photos_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/photo_source_sheet_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photos_grid_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "صور المنتج" (admin, `Permission.editProductPhotos`): the photos of a
/// saved product. Each change is saved at once.
class ProductPhotosScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<ProductPhotosCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _PhotosView(),
  );
}

class _PhotosView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ProductPhotosCubit>();
    final body = switch (context.watch<ProductPhotosCubit>().state) {
      ProductPhotosLoading() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(),
      ),
      ProductPhotosNotFound() => CenteredScroll(
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: l10n.productNotFoundTitle,
          message: l10n.productNotFoundMessage,
          actionLabel: l10n.backToCatalog,
          onAction: () => context.goNamed(Routes.productsName),
        ),
      ),
      ProductPhotosFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      ProductPhotosFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.productLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final ProductPhotosReady s => _Photos(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.productPhotosTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Photos extends StatefulWidget {
  const new({required this.state});

  final ProductPhotosReady state;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  /// Kept per address, so a change never loads the other photos again.
  final Map<String, ImageProvider?> _images = {};

  Future<void> _add() async {
    final cubit = context.read<ProductPhotosCubit>();
    final source = await showPhotoSourceSheet(context);
    if (source != null) await cubit.add(source);
  }

  Future<void> _remove(int index) async {
    final l10n = context.l10n;
    final cubit = context.read<ProductPhotosCubit>();
    final yes = await showConfirmDialog(
      context: context,
      title: l10n.productPhotoDeleteTitle,
      message: l10n.productPhotoDeleteMessage,
      confirmLabel: l10n.productPhotoRemove,
      cancelLabel: l10n.cancel,
      // The label with an icon does not fit beside "إلغاء".
      confirmIcon: null,
    );
    if (yes) await cubit.remove(index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final s = widget.state;
    final cubit = context.read<ProductPhotosCubit>();
    final photos = s.product.orderedImages;
    final muted = typo.label.copyWith(color: colors.muted);
    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        Text(
          s.product.name,
          style: typo.bodyStrong.copyWith(color: colors.ink),
        ),
        const SizedBox(height: KSpacing.s4),
        Text(
          l10n.productPhotosCount(
            photos.length,
            ProductImageModel.maxPerProduct,
          ),
          style: muted,
        ),
        const SizedBox(height: KSpacing.s16),
        if (photos.isEmpty)
          EmptyState(
            icon: Icons.add_a_photo_outlined,
            title: l10n.productPhotosEmptyTitle,
            message: l10n.productPhotoHint,
          )
        else ...[
          ProductPhotosGridWidget(
            images: [
              for (final image in photos)
                _images.putIfAbsent(
                  image.url,
                  () => ProductThumb.imageFor(image.url),
                ),
            ],
            enabled: !s.busy,
            onMove: (from, to) => unawaited(cubit.move(from, to)),
            onRemove: (i) => unawaited(_remove(i)),
          ),
          const SizedBox(height: KSpacing.s8),
          if (photos.length > 1) Text(l10n.productPhotoOrderHint, style: muted),
        ],
        const SizedBox(height: KSpacing.s16),
        if (s.error case final error?) ...[
          if (error.type == ApiErrorType.network)
            const StatusBanner.offline()
          else
            StatusBanner(message: l10n.errorMessage(error)),
          const SizedBox(height: KSpacing.s12),
        ],
        if (s.pickError case final code?) ...[
          StatusBanner.notice(message: l10n.fieldError(code)),
          const SizedBox(height: KSpacing.s12),
        ],
        if (photos.length < ProductImageModel.maxPerProduct || s.busy)
          AppButton(
            label: l10n.productPhotoAdd,
            icon: Icons.add_a_photo_outlined,
            isLoading: s.busy,
            expand: true,
            onPressed: s.busy ? null : () => unawaited(_add()),
          ),
      ],
    );
  }
}
