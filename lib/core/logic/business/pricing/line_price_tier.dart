import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';

/// The price a sale line starts on (Saleh, 2026-12-18): from the
/// customer's type and the product's main category. A walk-in sale (no
/// customer, [customerType] null) is [CustomerType.public].
///
/// - human (طبيب / عموم): doctor → first, everyone else → second.
/// - dental (طبيب / طالب): student → second, everyone else → first.
/// - labs (جملة / مفرق): lab → first, everyone else → second.
/// - pharmacists, braces, medical_devices (صيدلي / عموم): pharmacist →
///   first, everyone else → second.
/// - a null or unknown key ("سعر 1" / "سعر 2"): second.
///
/// The server sets the same default (docs/api_contract.md, target); the
/// app uses this only to show which price a product will be sold at
/// before it is on the sale. The seller can switch any line.
PriceTier defaultPriceTier({
  required String? mainKey,
  required CustomerType? customerType,
  required Map<String, PriceLabelSet> table,
}) => tierFor(
  priceLabelsFor(key: mainKey, parentKey: null, table: table),
  customerType,
);

/// [defaultPriceTier] once the category's price names are known.
PriceTier tierFor(PriceLabelSet labels, CustomerType? customerType) {
  final type = customerType ?? CustomerType.public;
  bool firstOnlyFor(CustomerType who) => type == who;
  final first = switch (labels) {
    PriceLabelSet.doctorPublic => firstOnlyFor(CustomerType.doctor),
    PriceLabelSet.doctorStudent => type != CustomerType.student,
    PriceLabelSet.wholesaleRetail => firstOnlyFor(CustomerType.lab),
    PriceLabelSet.pharmacistPublic => firstOnlyFor(CustomerType.pharmacist),
    PriceLabelSet.fallback => false,
  };
  return first ? PriceTier.first : PriceTier.second;
}
