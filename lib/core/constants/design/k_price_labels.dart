import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';

/// The one table of price names by main category key (CLAUDE.md section 1,
/// docs/api_contract.md "Price labels"). Read through `priceLabelsFor`.
abstract final class KPriceLabels {
  static const Map<String, PriceLabelSet> byMainKey = {
    'human': PriceLabelSet.doctorPublic,
    'dental': PriceLabelSet.doctorStudent,
    'labs': PriceLabelSet.wholesaleRetail,
    'pharmacists': PriceLabelSet.pharmacistPublic,
    'braces': PriceLabelSet.pharmacistPublic,
    'medical_devices': PriceLabelSet.pharmacistPublic,
  };
}
