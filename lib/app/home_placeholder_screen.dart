import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Temporary home until Phase 2 adds real screens.
class HomePlaceholderScreen extends StatelessWidget {
  const new({required this.showGalleryLink, super.key});

  final bool showGalleryLink;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.homePlaceholder),
            if (showGalleryLink)
              TextButton(
                onPressed: () => context.push(AppRoutes.gallery),
                child: Text(l10n.openGallery),
              ),
          ],
        ),
      ),
    );
  }
}

abstract final class AppRoutes {
  static const home = '/';
  static const gallery = '/gallery';
  static const splash = '/splash';
  static const login = '/login';
}
