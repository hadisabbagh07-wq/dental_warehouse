import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ValidationFailure failureOf({
    String name = 'عيادة الشفاء',
    CustomerType? type = CustomerType.clinic,
    String phone = '0944123456',
    String phone2 = '',
  }) =>
      CustomerDraft.validate(
            name: name,
            type: type,
            phone: phone,
            phone2: phone2,
          ).failureOrNull!
          as ValidationFailure;

  test('accepts the required fields and trims every value', () {
    final draft = CustomerDraft.validate(
      name: '  عيادة الشفاء ',
      type: CustomerType.clinic,
      phone: ' 0944 123-456 ',
      address: '  دمشق - المزة ',
      organization: ' ',
      notes: ' يدفع آخر الشهر ',
    ).valueOrNull!;
    expect(draft.name, 'عيادة الشفاء');
    expect(draft.type, CustomerType.clinic);
    expect(draft.phone, '0944123456');
    expect(draft.phone2, isNull);
    expect(draft.address, 'دمشق - المزة');
    expect(draft.organization, isNull);
    expect(draft.notes, 'يدفع آخر الشهر');
  });

  test('Arabic-Indic digits and a leading + are accepted', () {
    final draft = CustomerDraft.validate(
      name: 'د. ليلى',
      type: CustomerType.dentist,
      phone: '٠٩٤٤١٢٣٤٥٦',
      phone2: '+963 11 222 3333',
    ).valueOrNull!;
    expect(draft.phone, '0944123456');
    expect(draft.phone2, '+963112223333');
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
    expect(failureOf(phone2: '12').errorsFor(CustomerDraft.phone2Field), [
      CustomerDraftError.phoneInvalid,
    ]);
  });

  test('every customer type has a stable order for pickers', () {
    expect(CustomerType.values, [
      CustomerType.clinic,
      CustomerType.dentist,
      CustomerType.student,
      CustomerType.other,
    ]);
  });
}
