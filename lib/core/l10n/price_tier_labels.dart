import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';

/// Arabic names of a product's two prices (CLAUDE.md section 1). The one
/// table is `KPriceLabels`; this only maps its sets to ARB strings. The
/// UI never shows `first` / `second` themselves.
extension PriceTierLabels on AppLocalizations {
  /// "سعر 1" / "سعر 2": last resort for a product whose main category key
  /// is null or unknown. Every other place names a price by its category.
  String _tierFallback(PriceTier tier) => switch (tier) {
    PriceTier.first => priceTierFallbackFirst,
    PriceTier.second => priceTierFallbackSecond,
  };

  /// Short name of [tier] for a product named by [set] (cards, chips).
  String tierShort(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
    (PriceLabelSet.doctorPublic, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.doctorStudent, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorStudent, PriceTier.second) => priceTierStudent,
    (PriceLabelSet.pharmacistPublic, PriceTier.first) => priceTierPharmacist,
    (PriceLabelSet.pharmacistPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.fallback, _) => _tierFallback(tier),
  };

  /// Long name ("سعر الطبيب") of [tier] for a product named by [set].
  String tierLong(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
    (PriceLabelSet.doctorPublic, PriceTier.first) => priceTierDoctorLong,
    (PriceLabelSet.doctorPublic, PriceTier.second) => priceTierPublicLong,
    (PriceLabelSet.doctorStudent, PriceTier.first) => priceTierDoctorLong,
    (PriceLabelSet.doctorStudent, PriceTier.second) => priceTierStudentLong,
    (PriceLabelSet.pharmacistPublic, PriceTier.first) =>
      priceTierPharmacistLong,
    (PriceLabelSet.pharmacistPublic, PriceTier.second) => priceTierPublicLong,
    (PriceLabelSet.fallback, _) => _tierFallback(tier),
  };

  /// The name of [tier] for a whole invoice whose lines are named by
  /// [sets] (the invoice price switch): each different name once, in a
  /// fixed order, e.g. "طبيب / صيدلي". The "سعر 1" / "سعر 2" fallback shows
  /// only when no line has a known category.
  String tierNames(Iterable<PriceLabelSet> sets, PriceTier tier) {
    final known = [
      for (final set in PriceLabelSet.values)
        if (set != PriceLabelSet.fallback && sets.contains(set)) set,
    ];
    if (known.isEmpty) return tierShort(PriceLabelSet.fallback, tier);
    return {for (final set in known) tierShort(set, tier)}.join(' / ');
  }
}
