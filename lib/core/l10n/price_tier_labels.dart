import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';

/// Arabic names of a product's two prices (CLAUDE.md section 1). The one
/// table is `KPriceLabels`; this only maps its sets to ARB strings.
extension PriceTierLabels on AppLocalizations {
  /// "السعر الأول" / "السعر الثاني": the invoice tier switch, the customer
  /// form, and any product whose main category is unknown.
  String tierGeneric(PriceTier tier) => switch (tier) {
    PriceTier.first => priceTierFirst,
    PriceTier.second => priceTierSecond,
  };

  /// Short name of [tier] for a product named by [set] (cards, chips).
  String tierShort(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
    (PriceLabelSet.doctorPublic, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.doctorStudent, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorStudent, PriceTier.second) => priceTierStudent,
    (PriceLabelSet.wholesaleRetail, PriceTier.first) => priceTierWholesale,
    (PriceLabelSet.wholesaleRetail, PriceTier.second) => priceTierRetail,
    (PriceLabelSet.pharmacistPublic, PriceTier.first) => priceTierPharmacist,
    (PriceLabelSet.pharmacistPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.generic, _) => tierGeneric(tier),
  };

  /// Long name ("سعر الطبيب") of [tier] for a product named by [set].
  String tierLong(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
    (PriceLabelSet.doctorPublic, PriceTier.first) => priceTierDoctorLong,
    (PriceLabelSet.doctorPublic, PriceTier.second) => priceTierPublicLong,
    (PriceLabelSet.doctorStudent, PriceTier.first) => priceTierDoctorLong,
    (PriceLabelSet.doctorStudent, PriceTier.second) => priceTierStudentLong,
    (PriceLabelSet.wholesaleRetail, PriceTier.first) => priceTierWholesaleLong,
    (PriceLabelSet.wholesaleRetail, PriceTier.second) => priceTierRetailLong,
    (PriceLabelSet.pharmacistPublic, PriceTier.first) =>
      priceTierPharmacistLong,
    (PriceLabelSet.pharmacistPublic, PriceTier.second) => priceTierPublicLong,
    (PriceLabelSet.generic, _) => tierGeneric(tier),
  };
}
