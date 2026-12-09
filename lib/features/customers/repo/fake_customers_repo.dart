import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/customer_page_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';

/// In-memory customers with the same contract as `CustomersRepoImpl`,
/// including the permission checks the server makes and the same
/// [ApiError] types.
final class FakeCustomersRepo implements CustomersRepo, CustomerAdminRepo {
  new({
    required this._permissions,
    List<CustomerModel> seed = fakeCustomers,
    this.latency = const Duration(milliseconds: 400),
    this.pageSize = 20,
  }) : _customers = [...seed],
       _nextId = seed.fold(0, (max, c) => c.id.value > max ? c.id.value : max);

  final PermissionsLookup _permissions;
  final List<CustomerModel> _customers;
  int _nextId;
  final Duration latency;
  final int pageSize;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  static const _notFound = ApiError(ApiErrorType.notFound, statusCode: 404);

  Future<ApiError?> _call([Permission? required]) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (required != null && !(await _permissions()).contains(required)) {
      return const ApiError(ApiErrorType.permission, statusCode: 403);
    }
    return null;
  }

  /// The server leaves out the credit limit for users without viewDebts.
  Future<CustomerModel> _visible(CustomerModel c) async =>
      (await _permissions()).contains(Permission.viewDebts)
      ? c
      : c.copyWith(creditLimit: null);

  /// The customer as stored, credit limit included, with no latency or
  /// permission check. Only for other fakes that play the server
  /// (`FakeInvoicesRepo`).
  CustomerModel? peek(CustomerId id) =>
      _customers.where((c) => c.id == id).firstOrNull;

  int _indexOf(CustomerId id) => _customers.indexWhere((c) => c.id == id);

  @override
  Future<ApiResult<CustomerPageModel>> list({
    String query = '',
    int page = 1,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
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
      CustomerPageModel(
        customers: [for (final c in slice) await _visible(c)],
        page: page,
        hasMore: matches.length > start + slice.length,
      ),
    );
  }

  @override
  Future<ApiResult<CustomerModel>> get(CustomerId id) async {
    if (await _call() case final failure?) return Failure(failure);
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft) async {
    if (await _call(Permission.manageCustomers) case final f?) {
      return Failure(f);
    }
    final customer = _fromDraft(CustomerId(++_nextId), draft, null);
    _customers.insert(0, customer);
    return Success(await _visible(customer));
  }

  @override
  Future<ApiResult<CustomerModel>> update(
    CustomerId id,
    CustomerDraft draft,
  ) async {
    if (await _call(Permission.manageCustomers) case final f?) {
      return Failure(f);
    }
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    _customers[i] = _fromDraft(id, draft, _customers[i].creditLimit);
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<ApiResult<CustomerModel>> setCreditLimit(
    CustomerId id,
    CreditLimit limit,
  ) async {
    // Checked on the device before any call, as in CustomersRepoImpl.
    if (creditLimitError(limit) case final error?) return Failure(error);
    if (await _call(Permission.editCreditLimit) case final f?) {
      return Failure(f);
    }
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    _customers[i] = _customers[i].copyWith(creditLimit: limit);
    return Success(await _visible(_customers[i]));
  }

  @override
  Future<ApiResult<void>> delete(CustomerId id) async {
    if (await _call(Permission.deleteCustomer) case final f?) return Failure(f);
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    _customers.removeAt(i);
    return const Success(null);
  }

  static CustomerModel _fromDraft(
    CustomerId id,
    CustomerDraft d,
    CreditLimit? limit,
  ) => CustomerModel(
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
