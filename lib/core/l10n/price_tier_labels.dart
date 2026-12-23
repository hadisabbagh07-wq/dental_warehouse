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

  /// Short name of [tier] for a product named by [names] (cards, chips).
  String tierShort(PriceNames names, PriceTier tier) =>
      names.serverName(tier) ?? _setShort(names.set, tier);

  String _setShort(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
    (PriceLabelSet.doctorPublic, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.doctorStudent, PriceTier.first) => priceTierDoctor,
    (PriceLabelSet.doctorStudent, PriceTier.second) => priceTierStudent,
    (PriceLabelSet.pharmacistPublic, PriceTier.first) => priceTierPharmacist,
    (PriceLabelSet.pharmacistPublic, PriceTier.second) => priceTierPublic,
    (PriceLabelSet.fallback, _) => _tierFallback(tier),
  };

  /// Long name ("سعر الطبيب") of [tier] for a product named by [names]. A
  /// name from the server shows as sent.
  String tierLong(PriceNames names, PriceTier tier) =>
      names.serverName(tier) ?? _setLong(names.set, tier);

  /// [tierLong] inside a sentence: "سعر الطبيب", or "سعر «طبيب»" for a name
  /// from the server.
  String tierInSentence(PriceNames names, PriceTier tier) =>
      switch (names.serverName(tier)) {
        final name? => priceNamed(name),
        null => _setLong(names.set, tier),
      };

  String _setLong(PriceLabelSet set, PriceTier tier) => switch ((set, tier)) {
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
  /// [lines] (the invoice price switch): each different name once, in a
  /// fixed order, e.g. "طبيب / صيدلي". The "سعر 1" / "سعر 2" fallback shows
  /// only when no line has a known name.
  String tierNames(Iterable<PriceNames> lines, PriceTier tier) {
    final known = [
      for (final set in PriceLabelSet.values)
        for (final names in lines)
          if (names.set == set && names != PriceLabelSet.fallback) names,
    ];
    if (known.isEmpty) return tierShort(PriceLabelSet.fallback, tier);
    return {for (final names in known) tierShort(names, tier)}.join(' / ');
  }
}
