import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/home_placeholder_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final config = ref.watch(appConfigProvider);
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    // Phase 2: send signed-out users to /login and block routes the
    // user's role cannot open. The server still enforces permissions.
    redirect: (context, state) => null,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) =>
            HomePlaceholderScreen(showGalleryLink: config.isDev),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
