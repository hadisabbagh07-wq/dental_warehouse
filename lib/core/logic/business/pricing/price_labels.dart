import 'package:freezed_annotation/freezed_annotation.dart';

/// The two prices every product has, with the exact Laravel keys of
/// `prices` and the values of `items[].price_tier`. Internal only: the UI
/// always names a price by its category (`PriceLabelSet`).
@JsonEnum()
enum PriceTier { first, second }

/// The names of a product's two prices, by its main category
/// (docs/api_contract.md "Price labels"). The Arabic text lives in ARB.
enum PriceLabelSet {
  /// human: طبيب / عموم.
  doctorPublic,

  /// dental: طبيب / طالب.
  doctorStudent,

  /// labs: جملة / مفرق.
  wholesaleRetail,

  /// pharmacists, braces, medical_devices: صيدلي / عموم.
  pharmacistPublic,

  /// Last resort for a null or unknown main key: "سعر 1" / "سعر 2".
  fallback,
}

/// The main category key of a product: its own `key`, else its parent's.
/// Subcategories have `key: null`.
String? mainCategoryKey({required String? key, required String? parentKey}) =>
    key ?? parentKey;

/// The one function that names a product's prices (CLAUDE.md section 1).
/// [table] is `KPriceLabels.byMainKey`; it is passed in so this file stays
/// pure Dart. A null or unknown main key gives [PriceLabelSet.fallback].
PriceLabelSet priceLabelsFor({
  required String? key,
  required String? parentKey,
  required Map<String, PriceLabelSet> table,
}) =>
    table[mainCategoryKey(key: key, parentKey: parentKey)] ??
    PriceLabelSet.fallback;
