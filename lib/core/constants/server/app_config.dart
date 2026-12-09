import 'package:dental_warehouse/core/constants/server/end_points.dart';

/// Build flavour of the app, chosen by the entrypoint.
enum Flavor { dev, prod }

/// Configuration read from `--dart-define` values at build time.
///
/// `API_BASE_URL` is the Laravel API root. `USE_FAKE_DATA=true` swaps every
/// repository for its in-memory fake, so the app runs without a backend.
final class AppConfig {
  const new _({
    required this.flavor,
    required this.apiBaseUrl,
    required this.useFakeData,
  });

  /// Builds a validated config.
  ///
  /// Throws [StateError] when real data is requested without a base URL,
  /// so a misconfigured build fails at start-up instead of on the first call.
  factory resolve({
    required Flavor flavor,
    required String apiBaseUrl,
    required bool useFakeData,
  }) {
    final url = apiBaseUrl.trim();
    if (!useFakeData && url.isEmpty) {
      throw StateError(
        'API_BASE_URL is required for the ${flavor.name} flavour '
        'unless USE_FAKE_DATA=true.',
      );
    }
    if (url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      final validScheme =
          uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
      if (!validScheme || uri.host.isEmpty) {
        throw StateError('API_BASE_URL must be an absolute http(s) URL.');
      }
      if (flavor == Flavor.prod && uri.scheme != 'https') {
        throw StateError('The prod flavour requires an https API_BASE_URL.');
      }
    }
    return AppConfig._(
      flavor: flavor,
      apiBaseUrl: url,
      useFakeData: useFakeData,
    );
  }

  /// Reads the values passed with `--dart-define`.
  factory fromEnvironment(Flavor flavor) => AppConfig.resolve(
    flavor: flavor,
    apiBaseUrl: EndPoints.host,
    useFakeData: const bool.fromEnvironment('USE_FAKE_DATA'),
  );

  final Flavor flavor;
  final String apiBaseUrl;
  final bool useFakeData;

  bool get isDev => flavor == Flavor.dev;
}
