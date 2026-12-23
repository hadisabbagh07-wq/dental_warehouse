import 'package:freezed_annotation/freezed_annotation.dart';

/// The two prices every product has, with the exact Laravel keys of
/// `prices` and the values of `items[].price_tier`. Internal only: the UI
/// always names a price by its category (`PriceLabelSet`).
@JsonEnum()
enum PriceTier { first, second }

/// The names of a product's two prices: the built-in set of its main
/// category ([PriceLabelSet]), or [ServerPriceNames] when the server names
/// at least one of them.
abstract interface class PriceNames {
  /// The built-in names, used for each price the server does not name.
  PriceLabelSet get set;

  /// The server's own name for [tier], shown as sent; null: use [set].
  String? serverName(PriceTier tier);
}

/// The built-in names of a product's two prices, by its main category
/// (docs/api_contract.md "Price labels"). The Arabic text lives in ARB.
enum PriceLabelSet implements PriceNames {
  /// human, labs: طبيب / عموم.
  doctorPublic,

  /// dental: طبيب / طالب.
  doctorStudent,

  /// pharmacists, braces, medical_devices: صيدلي / عموم.
  pharmacistPublic,

  /// Last resort for a null or unknown main key: "سعر 1" / "سعر 2".
  fallback;

  @override
  PriceLabelSet get set => this;

  @override
  String? serverName(PriceTier tier) => null;
}

/// What a category calls its two prices (`first_price_label`,
/// `second_price_label`); null or blank when it does not say.
typedef CategoryPriceLabels = ({String? first, String? second});

/// Price names with at least one from the server.
@immutable
final class ServerPriceNames implements PriceNames {
  const new({required this.set, this.first, this.second})
    : assert(first != null || second != null, 'use the set alone');

  @override
  final PriceLabelSet set;
  final String? first;
  final String? second;

  @override
  String? serverName(PriceTier tier) => switch (tier) {
    PriceTier.first => first,
    PriceTier.second => second,
  };

  @override
  bool operator ==(Object other) =>
      other is ServerPriceNames &&
      other.set == set &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(set, first, second);

  @override
  String toString() => 'ServerPriceNames($first, $second, $set)';
}

/// The main category key of a product: its own `key`, else its parent's.
/// Subcategories have `key: null`.
String? mainCategoryKey({required String? key, required String? parentKey}) =>
    key ?? parentKey;

/// The one function that names a product's prices (CLAUDE.md section 1).
/// Each price takes the first name there is: the category's own label from
/// the server ([own]), its parent's ([parent]), then the built-in [table]
/// by main key. A null or unknown main key gives [PriceLabelSet.fallback].
///
/// [table] is `KPriceLabels.byMainKey`; it is passed in so this file stays
/// pure Dart.
PriceNames priceLabelsFor({
  required String? key,
  required String? parentKey,
  required Map<String, PriceLabelSet> table,
  CategoryPriceLabels? own,
  CategoryPriceLabels? parent,
}) {
  final set =
      table[mainCategoryKey(key: key, parentKey: parentKey)] ??
      PriceLabelSet.fallback;
  final first = _usable(own?.first) ?? _usable(parent?.first);
  final second = _usable(own?.second) ?? _usable(parent?.second);
  return first == null && second == null
      ? set
      : ServerPriceNames(set: set, first: first, second: second);
}

/// The API's own generic names. They say nothing to a seller and the app
/// never shows them (Saleh, 2026-12-18), so they count as missing.
const _generic = {'السعر الأول', 'السعر الثاني'};

/// [label] without outer spaces; null when it is blank or generic.
String? _usable(String? label) {
  final text = label?.trim() ?? '';
  return text.isEmpty || _generic.contains(text) ? null : text;
}
