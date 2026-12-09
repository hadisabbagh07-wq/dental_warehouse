import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/gallery/ui/screens/gallery_screen.dart';
import 'package:go_router/go_router.dart';

/// The dev-only component gallery route. Only `main_dev.dart` (and tests)
/// import this file; `main_prod.dart` must never reach it, which
/// tool/prod_import_audit.dart enforces in check.sh.
final GoRoute galleryRoute = GoRoute(
  path: Routes.gallery,
  name: Routes.galleryName,
  builder: (context, state) => const GalleryScreen(),
);
