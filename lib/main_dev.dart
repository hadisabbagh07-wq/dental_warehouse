import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/fake_repos.dart';
import 'package:dental_warehouse/features/gallery/gallery_route.dart';

Future<void> main() => bootstrap(
  Flavor.dev,
  devRoutes: [galleryRoute],
  registerFakeRepos: registerFakeRepos,
);
