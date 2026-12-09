import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/home_placeholder_screen.dart';
import 'package:dental_warehouse/core/design_system/gallery/gallery_screen.dart';
import 'package:dental_warehouse/features/auth/presentation/login/login_screen.dart';
import 'package:dental_warehouse/features/auth/presentation/splash/splash_screen.dart';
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
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      // Dev-only: the component gallery never ships in prod builds.
      if (config.isDev)
        GoRoute(
          path: AppRoutes.gallery,
          builder: (context, state) => const GalleryScreen(),
        ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
