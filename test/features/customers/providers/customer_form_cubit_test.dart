import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_state.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements CustomersRepo;

class _MockAdmin extends Mock implements CustomerAdminRepo;

FakeCustomersRepo _repo(Role role) => FakeCustomersRepo(
  permissions: () async => defaultPermissionsFor(role),
  latency: Duration.zero,
);

CustomerFormValues _valid({String usd = '', String syp = ''}) =>
    CustomerFormValues(
      name: 'عيادة الأمل',
      type: CustomerType.clinic,
      phone: '0944 000 111',
      organization: 'عيادة الأمل',
      creditUsd: usd,
      creditSyp: syp,
    );

void _fill(CustomerFormCubit c, CustomerFormValues v) =>
    c.edit('all', (_) => v);

void main() {
  setUpAll(() {
    registerFallbackValue(const CustomerId(0));
    registerFallbackValue(const CreditLimit());
    registerFallbackValue(
      CustomerDraft.validate(
        name: 'x',
        type: CustomerType.other,
        phone: '0944000111',
      ).valueOrNull,
    );
  });

  test('add starts as an empty, clean form', () {
    final c = CustomerFormCubit(_MockRepo(), _MockAdmin());
    addTearDown(c.close);
    expect(c.state, isA<CustomerFormEditing>());
    expect(c.state.isDirty, isFalse);
    c.edit(CustomerDraft.nameField, (v) => v.copyWith(name: 'x'));
    expect(c.state.isDirty, isTrue);
  });

  blocTest<CustomerFormCubit, CustomerFormState>(
    'invalid input shows field errors and never reaches the repo',
    build: () => CustomerFormCubit(_MockRepo(), _MockAdmin()),
    act: (c) => c.submit(),
    verify: (c) {
      final s = c.state as CustomerFormEditing;
      expect(s.fieldErrors.keys, {
        CustomerDraft.nameField,
        CustomerDraft.typeField,
        CustomerDraft.phoneField,
      });
      expect(s.submitting, isFalse);
    },
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'editing a field clears only its errors',
    build: () => CustomerFormCubit(_MockRepo(), _MockAdmin()),
    act: (c) async {
      await c.submit();
      c.edit(CustomerDraft.nameField, (v) => v.copyWith(name: 'أ'));
    },
    verify: (c) => expect((c.state as CustomerFormEditing).fieldErrors.keys, {
      CustomerDraft.typeField,
      CustomerDraft.phoneField,
    }),
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'a worker adds a customer: submitting, then saved',
    build: () {
      final repo = _repo(Role.worker);
      return CustomerFormCubit(repo, repo);
    },
    act: (c) async {
      _fill(c, _valid());
      await c.submit();
    },
    skip: 1,
    expect: () => [
      isA<CustomerFormEditing>().having((s) => s.submitting, 'sub', isTrue),
      isA<CustomerFormSaved>()
          .having((s) => s.customer.name, 'name', 'عيادة الأمل')
          .having((s) => s.customer.phone, 'phone', '0944000111'),
    ],
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'bad credit amounts are field errors (admin)',
    build: () {
      final repo = _repo(Role.admin);
      return CustomerFormCubit(repo, repo, canEditCreditLimit: true);
    },
    act: (c) async {
      _fill(c, _valid(usd: '1.234', syp: 'abc'));
      await c.submit();
    },
    verify: (c) => expect((c.state as CustomerFormEditing).fieldErrors, {
      CreditLimit.usdField: [AmountError.tooManyDecimals],
      CreditLimit.sypField: [AmountError.invalid],
    }),
  );

  late FakeCustomersRepo adminRepo;
  blocTest<CustomerFormCubit, CustomerFormState>(
    'admin adds with a credit limit: both are saved',
    setUp: () => adminRepo = _repo(Role.admin),
    build: () =>
        CustomerFormCubit(adminRepo, adminRepo, canEditCreditLimit: true),
    act: (c) async {
      _fill(c, _valid(usd: '150', syp: '٥٠٠٠٠٠'));
      await c.submit();
    },
    verify: (c) async {
      final saved = (c.state as CustomerFormSaved).customer;
      const limit = CreditLimit(
        usd: Money.usdCents(15000),
        syp: Money.syp(500000),
      );
      expect(saved.creditLimit, limit);
      expect((await adminRepo.get(saved.id)).dataOrNull?.creditLimit, limit);
    },
  );

  test('edit: loads the customer, an unchanged limit is not re-sent', () async {
    final repo = _MockRepo();
    final admin = _MockAdmin();
    when(() => repo.get(const CustomerId(1)))
        .thenAnswer((_) async => Success(fakeCustomers.first));
    when(() => repo.update(any(), any()))
        .thenAnswer((_) async => Success(fakeCustomers.first));
    final c = CustomerFormCubit(
      repo,
      admin,
      id: const CustomerId(1),
      canEditCreditLimit: true,
    );
    addTearDown(c.close);

    expect(c.state, const CustomerFormState.loading());
    await c.load();
    final loaded = c.state as CustomerFormEditing;
    // Grouped as typed in the field (Phase 4a review).
    expect(loaded.values.creditUsd, '1,500.00');
    expect(loaded.values.creditSyp, '5,000,000');
    expect(c.state.isDirty, isFalse);

    c.edit(CustomerDraft.notesField, (v) => v.copyWith(notes: 'جديد'));
    await c.submit();
    expect(c.state, isA<CustomerFormSaved>());
    verify(() => repo.update(const CustomerId(1), any())).called(1);
    verifyNever(() => admin.setCreditLimit(any(), any()));
  });

  blocTest<CustomerFormCubit, CustomerFormState>(
    'edit: a failed load is a failure state',
    build: () {
      final repo = _repo(Role.worker)..offline = true;
      return CustomerFormCubit(repo, repo, id: const CustomerId(1));
    },
    act: (c) => c.load(),
    expect: () => [
      const CustomerFormState.loading(),
      const CustomerFormState.failure(ApiError(ApiErrorType.network)),
    ],
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'server field errors (422) go under their fields',
    build: () {
      final repo = _MockRepo();
      when(() => repo.create(any())).thenAnswer(
        (_) async => const Failure(
          ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            fieldErrors: {
              'phone': ['رقم الهاتف مستخدم لزبون آخر'],
            },
          ),
        ),
      );
      return CustomerFormCubit(repo, _MockAdmin());
    },
    act: (c) async {
      _fill(c, _valid());
      await c.submit();
    },
    verify: (c) {
      final s = c.state as CustomerFormEditing;
      expect(s.fieldErrors, {
        'phone': ['رقم الهاتف مستخدم لزبون آخر'],
      });
      expect(s.error, isNull);
      expect(s.submitting, isFalse);
    },
  );

  test('a failed credit-limit save keeps the form; retry updates, never adds '
      'a second customer', () async {
    final repo = _MockRepo();
    final admin = _MockAdmin();
    final created = fakeCustomers.first.copyWith(id: const CustomerId(50));
    when(() => repo.create(any())).thenAnswer((_) async => Success(created));
    when(() => repo.update(any(), any()))
        .thenAnswer((_) async => Success(created));
    var limitCalls = 0;
    when(() => admin.setCreditLimit(any(), any())).thenAnswer((_) async {
      limitCalls++;
      return limitCalls == 1
          ? const Failure(ApiError(ApiErrorType.network))
          : Success(created);
    });
    final c = CustomerFormCubit(repo, admin, canEditCreditLimit: true);
    addTearDown(c.close);

    _fill(c, _valid(usd: '10'));
    await c.submit();
    final failed = c.state as CustomerFormEditing;
    expect(failed.error?.type, ApiErrorType.network);
    expect(failed.submitting, isFalse);

    await c.submit();
    expect(c.state, isA<CustomerFormSaved>());
    verify(() => repo.create(any())).called(1);
    verify(() => repo.update(const CustomerId(50), any())).called(1);
  });
}
