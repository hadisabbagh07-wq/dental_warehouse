import 'package:dental_warehouse/core/l10n/generated/app_localizations.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  // Saleh, 2026-12-18: the UI always names a price by its category.
  const short = <PriceLabelSet, (String, String)>{
    PriceLabelSet.doctorPublic: ('طبيب', 'عموم'),
    PriceLabelSet.doctorStudent: ('طبيب', 'طالب'),
    PriceLabelSet.wholesaleRetail: ('جملة', 'مفرق'),
    PriceLabelSet.pharmacistPublic: ('صيدلي', 'عموم'),
    PriceLabelSet.fallback: ('سعر 1', 'سعر 2'),
  };

  group('tierShort', () {
    for (final MapEntry(key: set, value: (first, second)) in short.entries) {
      test('${set.name}: $first / $second', () {
        expect(l10n.tierShort(set, PriceTier.first), first);
        expect(l10n.tierShort(set, PriceTier.second), second);
      });
    }
  });

  test('tierLong names the category price', () {
    expect(
      l10n.tierLong(PriceLabelSet.doctorStudent, PriceTier.second),
      'سعر الطالب',
    );
    expect(
      l10n.tierLong(PriceLabelSet.wholesaleRetail, PriceTier.first),
      'سعر الجملة',
    );
    expect(l10n.tierLong(PriceLabelSet.fallback, PriceTier.second), 'سعر 2');
  });

  test('no name is ever the generic "السعر الأول" / "السعر الثاني"', () {
    for (final set in PriceLabelSet.values) {
      for (final tier in PriceTier.values) {
        for (final name in [
          l10n.tierShort(set, tier),
          l10n.tierLong(set, tier),
        ]) {
          expect(name, isNot(anyOf('السعر الأول', 'السعر الثاني')));
        }
      }
    }
  });
}
