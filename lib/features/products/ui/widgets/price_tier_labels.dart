import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';

/// Arabic names of the four price tiers, short (cards) and long (details).
extension PriceTierLabels on AppLocalizations {
  String tierShort(PricingTier tier) => switch (tier) {
    PricingTier.student => priceTierStudent,
    PricingTier.doctor => priceTierDoctor,
    PricingTier.pharmacist => priceTierPharmacist,
    PricingTier.public => priceTierPublic,
  };

  String tierLong(PricingTier tier) => switch (tier) {
    PricingTier.student => priceTierStudentLong,
    PricingTier.doctor => priceTierDoctorLong,
    PricingTier.pharmacist => priceTierPharmacistLong,
    PricingTier.public => priceTierPublicLong,
  };
}
