import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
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

FakeCustomersRepo _repo(Role role) => FakeCustomersRepo(
  permissions: () async => defaultPermissionsFor(role),
  latency: Duration.zero,
);

const _valid = CustomerFormValues(
  name: 'د. ياسر عبد الله',
  priceTier: PriceTier.first,
  phone: '0944 999 888',
  shopName: 'صيدلية الحياة',
);

void _fill(CustomerFormCubit c, CustomerFormValues v) =>
    c.edit('all', (_) => v);

void main() {
  setUpAll(() {
    registerFallbackValue(const CustomerId(0));
    registerFallbackValue(
      CustomerDraft.validate(
        name: 'x',
        priceTier: PriceTier.second,
        phone: '0944000111',
      ).valueOrNull,
    );
  });

  test('add starts as an empty, clean form', () {
    final c = CustomerFormCubit(_MockRepo());
    addTearDown(c.close);
    expect(c.state, isA<CustomerFormEditing>());
    expect(c.state.isDirty, isFalse);
    c.edit(CustomerDraft.nameField, (v) => v.copyWith(name: 'x'));
    expect(c.state.isDirty, isTrue);
  });

  blocTest<CustomerFormCubit, CustomerFormState>(
    'invalid input shows field errors and never reaches the repo',
    build: () => CustomerFormCubit(_MockRepo()),
    act: (c) => c.submit(),
    verify: (c) {
      final s = c.state as CustomerFormEditing;
      expect(s.fieldErrors.keys, {
        CustomerDraft.nameField,
        CustomerDraft.priceTierField,
        CustomerDraft.phoneField,
      });
      expect(s.submitting, isFalse);
    },
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'editing a field clears only its errors',
    build: () => CustomerFormCubit(_MockRepo()),
    act: (c) async {
      await c.submit();
      c.edit(CustomerDraft.nameField, (v) => v.copyWith(name: 'أ'));
    },
    verify: (c) => expect((c.state as CustomerFormEditing).fieldErrors.keys, {
      CustomerDraft.priceTierField,
      CustomerDraft.phoneField,
    }),
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'a worker adds a customer: submitting, then saved',
    build: () => CustomerFormCubit(_repo(Role.worker)),
    act: (c) async {
      _fill(c, _valid);
      await c.submit();
    },
    skip: 1,
    expect: () => [
      isA<CustomerFormEditing>().having((s) => s.submitting, 'sub', isTrue),
      isA<CustomerFormSaved>()
          .having((s) => s.customer.name, 'name', 'د. ياسر عبد الله')
          .having((s) => s.customer.priceTier, 'tier', PriceTier.first)
          .having((s) => s.customer.shopName, 'shop', 'صيدلية الحياة')
          .having((s) => s.customer.phone, 'phone', '0944999888'),
    ],
  );

  test('edit: loads the customer, then saves the changes', () async {
    final repo = _repo(Role.admin);
    final c = CustomerFormCubit(repo, id: const CustomerId(2));
    addTearDown(c.close);

    expect(c.state, const CustomerFormState.loading());
    await c.load();
    final loaded = c.state as CustomerFormEditing;
    expect(loaded.values.priceTier, PriceTier.first);
    expect(loaded.values.shopName, 'مركز حداد لطب الأسنان');
    expect(c.state.isDirty, isFalse);

    c.edit(CustomerDraft.shopNameField, (v) => v.copyWith(shopName: ' '));
    await c.submit();
    final saved = (c.state as CustomerFormSaved).customer;
    expect(saved.shopName, isNull);
    expect((await repo.get(const CustomerId(2))).dataOrNull?.shopName, isNull);
  });

  test(
    'a worker editing gets the 403 as a form error; nothing saved',
    () async {
      final repo = _repo(Role.worker);
      final c = CustomerFormCubit(repo, id: const CustomerId(2));
      addTearDown(c.close);
      await c.load();
      c.edit(CustomerDraft.notesField, (v) => v.copyWith(notes: 'جديد'));
      await c.submit();

      final s = c.state as CustomerFormEditing;
      expect(s.error?.type, ApiErrorType.permission);
      expect(s.fieldErrors, isEmpty);
      expect(s.submitting, isFalse);
      expect(s.isDirty, isTrue);
      expect((await repo.get(const CustomerId(2))).dataOrNull?.notes, isNull);
    },
  );

  blocTest<CustomerFormCubit, CustomerFormState>(
    'edit: a failed load is a failure state',
    build: () => CustomerFormCubit(
      _repo(Role.worker)..offline = true,
      id: const CustomerId(1),
    ),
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
              'price_tier': ['فئة السعر لازم تكون: first أو second.'],
            },
          ),
        ),
      );
      return CustomerFormCubit(repo);
    },
    act: (c) async {
      _fill(c, _valid);
      await c.submit();
    },
    verify: (c) {
      final s = c.state as CustomerFormEditing;
      expect(s.fieldErrors, {
        'price_tier': ['فئة السعر لازم تكون: first أو second.'],
      });
      expect(s.error, isNull);
      expect(s.submitting, isFalse);
    },
  );

  test('a failed add keeps the form; the retry adds once', () async {
    final repo = _MockRepo();
    var calls = 0;
    when(() => repo.create(any())).thenAnswer((_) async {
      calls++;
      return calls == 1
          ? const Failure(ApiError(ApiErrorType.network))
          : Success(fakeCustomers.last);
    });
    final c = CustomerFormCubit(repo);
    addTearDown(c.close);

    _fill(c, _valid);
    await c.submit();
    final failed = c.state as CustomerFormEditing;
    expect(failed.error?.type, ApiErrorType.network);
    expect(failed.submitting, isFalse);

    await c.submit();
    expect(c.state, CustomerFormState.saved(fakeCustomers.last));
    verify(() => repo.create(any())).called(2);
    verifyNever(() => repo.update(any(), any()));
  });

  test('a second submit while saving is ignored', () async {
    final repo = _repo(Role.worker);
    final c = CustomerFormCubit(repo);
    addTearDown(c.close);
    _fill(c, _valid);
    await Future.wait([c.submit(), c.submit()]);
    final page = (await repo.list(query: 'صيدلية الحياة')).dataOrNull!;
    // The seed already has one; the form added exactly one more.
    expect(page.items, hasLength(2));
  });
}
