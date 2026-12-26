/// Keys for the local Hive cache (CLAUDE.md v2 section 5).
///
/// Never add a key for the auth token: it lives only in
/// `flutter_secure_storage` (`TokenService`).
abstract final class KKeys {
  /// The app's one Hive box.
  static const cacheBox = 'app_cache';

  /// Theme mode chosen on this device: `system` / `light` / `dark`.
  static const themeMode = 'theme_mode';

  /// Products seen online, for offline search (JSON, no wholesale prices).
  static const catalogProducts = 'catalog_products';

  /// Categories and brands for the catalog filters (JSON).
  static const catalogFilters = 'catalog_filters';

  /// Products seen online, in the Laravel shape, without any cost (JSON).
  static const productsCache = 'products_cache';

  /// The category tree from `/categories?tree=1` (JSON).
  static const categoryTreeCache = 'category_tree_cache';

  /// The last exchange rate fetched (JSON).
  static const exchangeRate = 'exchange_rate';

  /// Currency prices are shown in on this device: `syp` / `usd`.
  static const priceCurrency = 'price_currency';

  /// The printer of this device, its paper and cash drawer (JSON).
  static const printerSettings = 'printer_settings';

  /// Prefix of the open server draft's id (an int, nothing else). One per
  /// user on this device: the key is `sale_draft_id_<userId>`
  /// (`saleDraftOf`).
  static const saleDraft = 'sale_draft_id';

  static String saleDraftOf(int userId) => '${saleDraft}_$userId';
}
