import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Invalid<CustomerDraft> failureOf({
    String name = 'صيدلية الحياة',
    CustomerType? type = CustomerType.pharmacist,
    String phone = '0944123456',
  }) =>
      CustomerDraft.validate(name: name, type: type, phone: phone)
          as Invalid<CustomerDraft>;

  test('accepts the required fields and trims every value', () {
    final draft = CustomerDraft.validate(
      name: '  د. ياسر عبد الله ',
      type: CustomerType.pharmacist,
      phone: ' 0944 999-888 ',
      shopName: ' صيدلية الحياة ',
      address: '  دمشق - المالكي ',
      notes: ' ',
    ).valueOrNull!;
    expect(draft.name, 'د. ياسر عبد الله');
    expect(draft.type, CustomerType.pharmacist);
    expect(draft.phone, '0944999888');
    expect(draft.shopName, 'صيدلية الحياة');
    expect(draft.address, 'دمشق - المالكي');
    expect(draft.notes, isNull);
  });

  test('Arabic-Indic digits and a leading + are accepted', () {
    final local = CustomerDraft.validate(
      name: 'ريم سليمان',
      type: CustomerType.student,
      phone: '٠٩٦٦١٢٣٤٥٦',
    ).valueOrNull!;
    final international = CustomerDraft.validate(
      name: 'ريم سليمان',
      type: CustomerType.student,
      phone: '+963 11 222 3333',
    ).valueOrNull!;
    expect(local.phone, '0966123456');
    expect(local.shopName, isNull);
    expect(international.phone, '+963112223333');
  });

  test('name, type and phone are required', () {
    final failure = failureOf(name: ' ', type: null, phone: '');
    expect(failure.errorsFor(CustomerDraft.nameField), [
      CustomerDraftError.nameRequired,
    ]);
    expect(failure.errorsFor(CustomerDraft.typeField), [
      CustomerDraftError.typeRequired,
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
    expect(CustomerDraft.typeField, 'type');
    expect(CustomerType.values.map((r) => r.name), [
      'doctor',
      'student',
      'pharmacist',
      'lab',
      'public',
    ]);
  });
}
