import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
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
    List<CustomerModel>? seed,
    this.latency = const Duration(milliseconds: 400),
    this.pageSize = 20,
    this.workersMayEdit = false,
  }) : _customers = [...seed ?? fakeCustomers] {
    _nextId = _customers.fold(
      0,
      (max, c) => c.id.value > max ? c.id.value : max,
    );
  }

  final PermissionsLookup _permissions;
  final List<CustomerModel> _customers;
  late int _nextId;
  final Duration latency;
  final int pageSize;

  /// False (the default) plays today's Laravel, which answers `403` to a
  /// user without `deleteCustomer` (a worker) on `PUT /customers/{id}`
  /// (ADR-0005).
  final bool workersMayEdit;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  static const _notFound = ApiError(
    ApiErrorType.notFound,
    statusCode: 404,
    code: 'not_found',
  );
  static const _forbidden = ApiError(
    ApiErrorType.permission,
    statusCode: 403,
    code: 'forbidden',
  );

  Future<ApiError?> _call([Permission? required]) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (required != null && !(await _permissions()).contains(required)) {
      return _forbidden;
    }
    return null;
  }

  /// The customer as stored, with no latency or permission check. Only for
  /// other fakes that play the server (`FakeInvoicesRepo`).
  CustomerModel? peek(CustomerId id) =>
      _customers.where((c) => c.id == id).firstOrNull;

  int _indexOf(CustomerId id) => _customers.indexWhere((c) => c.id == id);

  @override
  Future<ApiResult<PageData<CustomerModel>>> list({
    String query = '',
    PriceTier? priceTier,
    int page = 1,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
    final q = query.trim().toLowerCase();
    final matches = _customers
        .where(
          (c) =>
              (priceTier == null || c.priceTier == priceTier) &&
              (q.isEmpty ||
                  c.name.toLowerCase().contains(q) ||
                  c.phone.contains(q) ||
                  (c.shopName?.toLowerCase().contains(q) ?? false)),
        )
        .toList();
    final start = (page - 1) * pageSize;
    final slice = matches.skip(start).take(pageSize).toList();
    final lastPage = matches.isEmpty ? 1 : (matches.length / pageSize).ceil();
    return Success(
      PageData(
        items: slice,
        pagination: Pagination(
          currentPage: page,
          lastPage: lastPage,
          perPage: pageSize,
          total: matches.length,
        ),
      ),
    );
  }

  @override
  Future<ApiResult<CustomerModel>> get(CustomerId id) async {
    if (await _call() case final failure?) return Failure(failure);
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    return Success(_customers[i]);
  }

  @override
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft) async {
    if (await _call(Permission.manageCustomers) case final f?) {
      return Failure(f);
    }
    final customer = _fromDraft(CustomerId(++_nextId), draft);
    _customers.insert(0, customer);
    return Success(customer);
  }

  @override
  Future<ApiResult<CustomerModel>> update(
    CustomerId id,
    CustomerDraft draft,
  ) async {
    if (await _call(Permission.manageCustomers) case final f?) {
      return Failure(f);
    }
    if (!workersMayEdit &&
        !(await _permissions()).contains(Permission.deleteCustomer)) {
      return const Failure(_forbidden);
    }
    final i = _indexOf(id);
    if (i < 0) return const Failure(_notFound);
    _customers[i] = _fromDraft(id, draft, createdAt: _customers[i].createdAt);
    return Success(_customers[i]);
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
    CustomerDraft d, {
    DateTime? createdAt,
  }) => CustomerModel(
    id: id,
    name: d.name,
    priceTier: d.priceTier,
    priceTierLabel: fakePriceTierLabels[d.priceTier],
    phone: d.phone,
    shopName: d.shopName,
    address: d.address,
    notes: d.notes,
    createdAt: createdAt,
  );
}
