import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Invalid<CustomerDraft> failureOf({
    String name = 'صيدلية الحياة',
    PriceTier? priceTier = PriceTier.first,
    String phone = '0944123456',
  }) =>
      CustomerDraft.validate(name: name, priceTier: priceTier, phone: phone)
          as Invalid<CustomerDraft>;

  test('accepts the required fields and trims every value', () {
    final draft = CustomerDraft.validate(
      name: '  د. ياسر عبد الله ',
      priceTier: PriceTier.first,
      phone: ' 0944 999-888 ',
      shopName: ' صيدلية الحياة ',
      address: '  دمشق - المالكي ',
      notes: ' ',
    ).valueOrNull!;
    expect(draft.name, 'د. ياسر عبد الله');
    expect(draft.priceTier, PriceTier.first);
    expect(draft.phone, '0944999888');
    expect(draft.shopName, 'صيدلية الحياة');
    expect(draft.address, 'دمشق - المالكي');
    expect(draft.notes, isNull);
  });

  test('Arabic-Indic digits and a leading + are accepted', () {
    final local = CustomerDraft.validate(
      name: 'ريم سليمان',
      priceTier: PriceTier.second,
      phone: '٠٩٦٦١٢٣٤٥٦',
    ).valueOrNull!;
    final international = CustomerDraft.validate(
      name: 'ريم سليمان',
      priceTier: PriceTier.second,
      phone: '+963 11 222 3333',
    ).valueOrNull!;
    expect(local.phone, '0966123456');
    expect(local.shopName, isNull);
    expect(international.phone, '+963112223333');
  });

  test('name, price tier and phone are required', () {
    final failure = failureOf(name: ' ', priceTier: null, phone: '');
    expect(failure.errorsFor(CustomerDraft.nameField), [
      CustomerDraftError.nameRequired,
    ]);
    expect(failure.errorsFor(CustomerDraft.priceTierField), [
      CustomerDraftError.priceTierRequired,
    ]);
    expect(failure.errorsFor(CustomerDraft.phoneField), [
      CustomerDraftError.phoneRequired,
    ]);
  });

  test('rejects phones that are not 7 to 15 digits', () {
    for (final phone in [
      '12345',
      '09441234567890123',
      '09-ab-1234',
      '++0944',
    ]) {
      expect(failureOf(phone: phone).errorsFor(CustomerDraft.phoneField), [
        CustomerDraftError.phoneInvalid,
      ], reason: phone);
    }
  });

  test('field names are the Laravel keys, so server errors land on them', () {
    expect(CustomerDraft.shopNameField, 'shop_name');
    expect(CustomerDraft.priceTierField, 'price_tier');
    expect(PriceTier.values.map((t) => t.name), ['first', 'second']);
  });
}
