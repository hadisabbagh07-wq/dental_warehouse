/// Keys for the local Hive cache (CLAUDE.md v2 section 5).
///
/// Never add a key for the auth token: it lives only in
/// `flutter_secure_storage` (`TokenService`).
abstract final class KKeys {
  /// The app's one Hive box.
  static const cacheBox = 'app_cache';

  /// Theme mode chosen on this device: `system` / `light` / `dark`.
  static const themeMode = 'theme_mode';
}
