import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "إضافة صورة": the camera or the phone's photos. Null when closed.
Future<PhotoSource?> showPhotoSourceSheet(BuildContext context) {
  final l10n = context.l10n;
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
  return showAppBottomSheet<PhotoSource>(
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
}
