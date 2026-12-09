import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/add_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/delete_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/edit_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/search_customers.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/set_credit_limit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Reader extends Mock implements CustomerReader;

class _Writer extends Mock implements CustomerWriter;

class _Limits extends Mock implements CreditLimitWriter;

class _Deleter extends Mock implements CustomerDeleter;

const _customer = Customer(
  id: CustomerId(3),
  name: 'عيادة الشفاء',
  type: CustomerType.clinic,
  phone: '0944123456',
);

CustomerDraft _validDraft() => CustomerDraft.validate(
  name: 'عيادة الشفاء',
  type: CustomerType.clinic,
  phone: '0944123456',
).valueOrNull!;

void main() {
  setUpAll(() {
    registerFallbackValue(_validDraft());
    registerFallbackValue(const CustomerId(0));
    registerFallbackValue(const CreditLimit());
  });

  test('SearchCustomers trims the query and passes the page', () async {
    final reader = _Reader();
    const page = CustomerPage(customers: [_customer], page: 2, hasMore: false);
    when(
      () => reader.list(
        query: any(named: 'query'),
        page: any(named: 'page'),
      ),
    ).thenAnswer((_) async => const Success(page));
    expect(
      await SearchCustomers(reader)(query: '  شفاء ', page: 2),
      const Success(page),
    );
    verify(() => reader.list(query: 'شفاء', page: 2)).called(1);
  });

  group('AddCustomer and EditCustomer validate before writing', () {
    late _Writer writer;
    setUp(() {
      writer = _Writer();
      when(() => writer.create(any()))
          .thenAnswer((_) async => const Success(_customer));
      when(() => writer.update(any(), any()))
          .thenAnswer((_) async => const Success(_customer));
    });

    test('invalid input never reaches the repository', () async {
      final add = await AddCustomer(writer)(name: '', type: null, phone: '');
      final edit = await EditCustomer(writer)(
        const CustomerId(3),
        name: '',
        type: CustomerType.other,
        phone: '1',
      );
      expect(add.failureOrNull, isA<ValidationFailure>());
      expect(edit.failureOrNull, isA<ValidationFailure>());
      verifyNever(() => writer.create(any()));
      verifyNever(() => writer.update(any(), any()));
    });

    test('valid input is saved', () async {
      expect(
        await AddCustomer(writer)(
          name: 'عيادة الشفاء',
          type: CustomerType.clinic,
          phone: '0944123456',
          notes: 'زبون قديم',
        ),
        const Success(_customer),
      );
      final created =
          verify(() => writer.create(captureAny())).captured.single
              as CustomerDraft;
      expect(created.notes, 'زبون قديم');

      expect(
        await EditCustomer(writer)(
          const CustomerId(3),
          name: 'عيادة الشفاء',
          type: CustomerType.clinic,
          phone: '0944123456',
        ),
        const Success(_customer),
      );
      verify(() => writer.update(const CustomerId(3), any())).called(1);
    });
  });

  test('SetCreditLimit validates the limit first', () async {
    final limits = _Limits();
    when(() => limits.setCreditLimit(any(), any()))
        .thenAnswer((_) async => const Success(_customer));
    final bad = await SetCreditLimit(limits)(
      const CustomerId(3),
      usd: const Money.usdCents(-5),
    );
    expect(bad.failureOrNull, isA<ValidationFailure>());
    verifyNever(() => limits.setCreditLimit(any(), any()));

    await SetCreditLimit(limits)(
      const CustomerId(3),
      syp: const Money.syp(500000),
    );
    verify(
      () => limits.setCreditLimit(
        const CustomerId(3),
        const CreditLimit(syp: Money.syp(500000)),
      ),
    ).called(1);
  });

  test('DeleteCustomer delegates and passes failures through', () async {
    final deleter = _Deleter();
    when(() => deleter.delete(any()))
        .thenAnswer((_) async => const Err(PermissionFailure()));
    expect(
      await DeleteCustomer(deleter)(const CustomerId(3)),
      const Err<void>(PermissionFailure()),
    );
  });
}
