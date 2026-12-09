import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/features/customers/data/fake_customers.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';

/// The signed-in user's permissions, as the server would know them.
typedef PermissionsLookup = Future<Set<Permission>> Function();

/// In-memory customers with the same contract as the API repository,
/// including permission checks the server makes.
final class FakeCustomerRepository implements CustomerRepository {
  new({
    required this._permissions,
    List<Customer> seed = fakeCustomers,
    this.latency = const Duration(milliseconds: 400),
    this.pageSize = 20,
  }) : _customers = [...seed],
       _nextId = seed.fold(0, (max, c) => c.id.value > max ? c.id.value : max);

  final PermissionsLookup _permissions;
  final List<Customer> _customers;
  int _nextId;
  final Duration latency;
  final int pageSize;

  /// When true every call fails with [NetworkFailure].
  bool offline = false;

  Future<Failure?> _call([Permission? required]) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const NetworkFailure();
    if (required != null && !(await _permissions()).contains(required)) {
      return const PermissionFailure();
    }
    return null;
  }

  /// The server leaves out the credit limit for users without viewDebts.
  Future<Customer> _visible(Customer c) async =>
      (await _permissions()).contains(Permission.viewDebts)
      ? c
      : c.copyWith(creditLimit: null);

  int _indexOf(CustomerId id) => _customers.indexWhere((c) => c.id == id);

  @override
  Future<Result<CustomerPage>> list({String query = '', int page = 1}) async {
    if (await _call() case final failure?) return Err(failure);
    final q = query.trim().toLowerCase();
    final matches = _customers.where(
      (c) =>
          q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.phone.contains(q) ||
          (c.phone2?.contains(q) ?? false) ||
          (c.organization?.toLowerCase().contains(q) ?? false),
    );
    final start = (page - 1) * pageSize;
    final slice = matches.skip(start).take(pageSize).toList();
    return Success(
      CustomerPage(
        customers: [for (final c in slice) await _visible(c)],
        page: page,
        hasMore: matches.length > start + slice.length,
      ),
    );
  }

  @override
  Future<Result<Customer>> get(CustomerId id) async {
    if (await _call() case final failure?) return Err(failure);
    final i = _indexOf(id);
    if (i < 0) return const Err(NotFoundFailure());
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<Result<Customer>> create(CustomerDraft draft) async {
    if (await _call(Permission.manageCustomers) case final f?) return Err(f);
    final customer = _fromDraft(CustomerId(++_nextId), draft, null);
    _customers.insert(0, customer);
    return Success(await _visible(customer));
  }

  @override
  Future<Result<Customer>> update(CustomerId id, CustomerDraft draft) async {
    if (await _call(Permission.manageCustomers) case final f?) return Err(f);
    final i = _indexOf(id);
    if (i < 0) return const Err(NotFoundFailure());
    _customers[i] = _fromDraft(id, draft, _customers[i].creditLimit);
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<Result<Customer>> setCreditLimit(
    CustomerId id,
    CreditLimit limit,
  ) async {
    if (await _call(Permission.editCreditLimit) case final f?) return Err(f);
    final i = _indexOf(id);
    if (i < 0) return const Err(NotFoundFailure());
    _customers[i] = _customers[i].copyWith(creditLimit: limit);
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<Result<void>> delete(CustomerId id) async {
    if (await _call(Permission.deleteCustomer) case final f?) return Err(f);
    final i = _indexOf(id);
    if (i < 0) return const Err(NotFoundFailure());
    _customers.removeAt(i);
    return const Success(null);
  }

  static Customer _fromDraft(
    CustomerId id,
    CustomerDraft d,
    CreditLimit? limit,
  ) => Customer(
    id: id,
    name: d.name,
    type: d.type,
    phone: d.phone,
    phone2: d.phone2,
    address: d.address,
    organization: d.organization,
    notes: d.notes,
    creditLimit: limit ?? const CreditLimit(),
  );
}
