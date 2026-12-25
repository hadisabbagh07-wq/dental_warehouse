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
    expect(l10n.tierLong(PriceLabelSet.fallback, PriceTier.second), 'سعر 2');
  });

  test('a name from the server shows as sent; the other keeps its own', () {
    const names = ServerPriceNames(
      set: PriceLabelSet.doctorStudent,
      first: 'عيادة',
    );
    expect(l10n.tierShort(names, PriceTier.first), 'عيادة');
    expect(l10n.tierLong(names, PriceTier.first), 'عيادة');
    expect(l10n.tierInSentence(names, PriceTier.first), 'سعر «عيادة»');
    expect(l10n.tierShort(names, PriceTier.second), 'طالب');
    expect(l10n.tierLong(names, PriceTier.second), 'سعر الطالب');
    expect(l10n.tierInSentence(names, PriceTier.second), 'سعر الطالب');
    expect(
      l10n.tierNames(const [
        PriceLabelSet.pharmacistPublic,
        names,
        PriceLabelSet.fallback,
      ], PriceTier.first),
      'عيادة / صيدلي',
    );
  });

  // The invoice price switch (a server before v14) names the prices of all
  // its lines.
  group('tierNames, one switch for lines of several categories', () {
    (String, String) names(Iterable<PriceLabelSet> sets) => (
      l10n.tierNames(sets, PriceTier.first),
      l10n.tierNames(sets, PriceTier.second),
    );
    const human = PriceLabelSet.doctorPublic;
    const dental = PriceLabelSet.doctorStudent;
    const pharmacy = PriceLabelSet.pharmacistPublic;
    const unknown = PriceLabelSet.fallback;

    test('one category: its own names', () {
      expect(names([dental]), ('طبيب', 'طالب'));
      expect(names([pharmacy, pharmacy]), ('صيدلي', 'عموم'));
    });

    test('mixed: every different name once', () {
      expect(names([dental, pharmacy]), ('طبيب / صيدلي', 'طالب / عموم'));
      expect(names([human, dental]), ('طبيب', 'عموم / طالب'));
      expect(names([human, pharmacy]), ('طبيب / صيدلي', 'عموم'));
      expect(names([human, dental, pharmacy]), ('طبيب / صيدلي', 'عموم / طالب'));
    });

    test('the order of the lines does not change the names', () {
      expect(names([pharmacy, dental]), names([dental, pharmacy]));
    });

    test('"سعر 1" / "سعر 2" only when no line has a known category', () {
      expect(names([unknown]), ('سعر 1', 'سعر 2'));
      expect(names([unknown, dental]), ('طبيب', 'طالب'));
      expect(names(const []), ('سعر 1', 'سعر 2'));
    });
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
