import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The optional product photo: "إضافة صورة" asks camera or library; once
/// chosen, a preview with "تغيير الصورة" and "حذف الصورة". It is uploaded
/// with the product (`image`).
class ProductPhotoFieldWidget extends StatelessWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  /// The preview's side.
  static const _preview = 96.0;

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
    if (source != null) await cubit.pickPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<ProductFormCubit>();
    final idle = !state.submitting;
    final photo = state.values.photo;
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
        if (photo == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.productPhotoAdd,
              icon: Icons.add_a_photo_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: idle ? choose : null,
            ),
          )
        else
          Row(
            children: [
              Semantics(
                label: l10n.productPhotoPreview,
                image: true,
                child: ClipRRect(
                  borderRadius: KRadii.thumbAll,
                  child: Image.memory(
                    photo.bytes,
                    width: _preview,
                    height: _preview,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              const SizedBox(width: KSpacing.s12),
              Expanded(
                child: Wrap(
                  spacing: KSpacing.s8,
                  runSpacing: KSpacing.s8,
                  children: [
                    AppButton(
                      label: l10n.productPhotoChange,
                      variant: AppButtonVariant.secondary,
                      onPressed: idle ? choose : null,
                    ),
                    AppButton(
                      label: l10n.productPhotoRemove,
                      variant: AppButtonVariant.ghost,
                      onPressed: idle ? cubit.removePhoto : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (error != null) ...[
          const SizedBox(height: KSpacing.s4),
          Text(error, style: typo.label.copyWith(color: colors.danger)),
        ],
      ],
    );
  }
}
