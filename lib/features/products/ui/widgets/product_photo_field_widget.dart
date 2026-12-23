import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photo_tile_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The optional product photos (up to 6): "إضافة صورة" asks camera or
/// library, where several can be chosen; the grid shows them in order, the
/// first marked "الرئيسية", and each can be moved or removed. They are
/// uploaded with the product.
class ProductPhotoFieldWidget extends StatelessWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  static const _columns = 3;

  Future<void> _choose(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<ProductFormCubit>();
    Widget option(String label, IconData icon, PhotoSource source) => Builder(
      builder: (context) => AppButton(
        label: label,
        icon: icon,
        variant: source == PhotoSource.camera
            ? AppButtonVariant.primary
            : AppButtonVariant.secondary,
        expand: true,
        onPressed: () => Navigator.of(context).pop(source),
      ),
    );
    final source = await showAppBottomSheet<PhotoSource>(
      context: context,
      title: l10n.productPhotoAdd,
      actions: [
        option(
          l10n.productPhotoCamera,
          Icons.photo_camera_outlined,
          PhotoSource.camera,
        ),
        option(
          l10n.productPhotoGallery,
          Icons.photo_library_outlined,
          PhotoSource.gallery,
        ),
      ],
      child: Text(
        l10n.productPhotoHint,
        style: context.typo.body.copyWith(color: context.colors.muted),
      ),
    );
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
          LayoutBuilder(
            builder: (context, box) {
              const gaps = KSpacing.s8 * (_columns - 1);
              final size = ((box.maxWidth - gaps) / _columns).floorToDouble();
              return Wrap(
                spacing: KSpacing.s8,
                runSpacing: KSpacing.s8,
                children: [
                  for (final (i, photo) in photos.indexed)
                    ProductPhotoTileWidget(
                      photo: photo,
                      index: i,
                      count: photos.length,
                      size: size,
                      enabled: idle,
                      onMove: cubit.movePhoto,
                      onRemove: () => cubit.removePhoto(i),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: KSpacing.s8),
        ],
        if (photos.length > 1) ...[
          Text(l10n.productPhotoOrderHint, style: hint),
          Text(l10n.productPhotoFirstOnly, style: hint),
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
