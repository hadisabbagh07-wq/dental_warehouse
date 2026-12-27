import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/photo_source_sheet_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photos_grid_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The optional product photos (up to 6): "إضافة صورة" asks camera or
/// library, where several can be chosen; the grid shows them in order, the
/// first marked "الرئيسية", and each can be moved or removed. They are
/// uploaded with the product.
class ProductPhotoFieldWidget extends StatelessWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  Future<void> _choose(BuildContext context) async {
    final cubit = context.read<ProductFormCubit>();
    final source = await showPhotoSourceSheet(context);
    if (source != null) await cubit.addPhotos(source);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<ProductFormCubit>();
    final idle = !state.submitting;
    final photos = state.values.photos;
    final hint = typo.label.copyWith(color: colors.muted);
    final error = switch (state.fieldErrors[ProductFormCubit.photoField]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    void choose() => unawaited(_choose(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.productPhotoLabel,
          style: typo.bodyStrong.copyWith(color: colors.ink),
        ),
        const SizedBox(height: KSpacing.s8),
        if (photos.isNotEmpty) ...[
          ProductPhotosGridWidget(
            images: [for (final photo in photos) MemoryImage(photo.bytes)],
            enabled: idle,
            onMove: cubit.movePhoto,
            onRemove: cubit.removePhoto,
          ),
          const SizedBox(height: KSpacing.s8),
        ],
        if (photos.length > 1) ...[
          Text(l10n.productPhotoOrderHint, style: hint),
          const SizedBox(height: KSpacing.s8),
        ],
        if (photos.length < ProductFormCubit.maxPhotos)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.productPhotoAdd,
              icon: Icons.add_a_photo_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: idle ? choose : null,
            ),
          ),
        if (error != null) ...[
          const SizedBox(height: KSpacing.s4),
          Text(error, style: typo.label.copyWith(color: colors.danger)),
        ],
      ],
    );
  }
}
