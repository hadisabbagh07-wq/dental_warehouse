import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_refs_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';

/// In-memory Laravel purchases with the same contract as
/// `PurchasesRepoImpl` (shared contract tests): newest first, the same
/// search, `403` for a worker, `404 not_found`. Seeded with three
/// purchases: two entered into stock and one cancelled.
final class FakePurchasesRepo implements PurchasesRepo {
  new({
    List<ProductModel>? catalog,
    this.latency = const Duration(milliseconds: 300),
    this._isAdmin,
  }) : _catalog = catalog ?? fakeCatalog {
    _seed();
  }

  final List<ProductModel> _catalog;
  final Duration latency;

  /// Whether the signed-in user is an admin, as Laravel knows from the
  /// token. Null: yes.
  final bool Function()? _isAdmin;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  /// When true every call answers `404`, as a server older than v12 does.
  bool missing = false;

  /// Newest first.
  final List<PurchaseModel> _purchases = [];

  static const _forbidden = ApiError(
    ApiErrorType.permission,
    statusCode: 403,
    code: ApiCodes.forbidden,
    message: 'هذا الإجراء غير مسموح لصلاحيتك.',
  );

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (missing) {
      return const ApiError(ApiErrorType.notFound, statusCode: 404);
    }
    if (!(_isAdmin?.call() ?? true)) return _forbidden;
    return null;
  }

  @override
  Future<ApiResult<PageData<PurchaseModel>>> purchases(
    PurchasesQueryRequest query,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final q = query.search.trim().toLowerCase();
    bool has(String? v) => v != null && v.toLowerCase().contains(q);
    final found = [
      for (final p in _purchases)
        if (q.isEmpty ||
            has(p.purchaseNumber) ||
            has(p.supplierName) ||
            has(p.supplierInvoiceNumber))
          p,
    ];
    final per = query.perPage;
    final last = found.isEmpty ? 1 : (found.length + per - 1) ~/ per;
    final start = (query.page - 1) * per;
    return Success(
      PageData(
        items: [for (final p in found.skip(start).take(per)) _row(p)],
        pagination: Pagination(
          currentPage: query.page,
          lastPage: last,
          perPage: per,
          total: found.length,
        ),
      ),
    );
  }

  @override
  Future<ApiResult<PurchaseModel>> purchase(int id) async {
    if (await _call() case final failure?) return Failure(failure);
    final found = _purchases.where((p) => p.id == id).firstOrNull;
    if (found == null) {
      return const Failure(
        ApiError(
          ApiErrorType.notFound,
          statusCode: 404,
          code: ApiCodes.notFound,
          message: 'فاتورة الشراء غير موجودة.',
        ),
      );
    }
    return Success(found);
  }

  /// Stock added by purchases made on this fake, per product id.
  final Map<int, int> _added = {};

  @override
  Future<ApiResult<PurchaseModel>> create(PurchaseRequest request) async {
    if (await _call() case final failure?) return Failure(failure);
    final fields = <String, List<String>>{};
    if (request.supplierName.trim().isEmpty) {
      fields['supplier_name'] = ['اسم المورّد مطلوب.'];
    }
    if (request.items.isEmpty) {
      fields['items'] = ['ضيف منتج واحد على الأقل لفاتورة الشراء.'];
    }
    final products = <(ProductModel, ProductUnitModel?)>[];
    for (final (i, line) in request.items.indexed) {
      if (line.unitCost.isZero) {
        fields['items.$i.unit_cost'] = ['تكلفة الوحدة مطلوبة.'];
      }
      final found = line.barcode == null
          ? _catalog.where((p) => p.id == line.productId).firstOrNull
          : _catalog
                .where(
                  (p) =>
                      p.barcode == line.barcode ||
                      p.units.any((u) => u.barcode == line.barcode),
                )
                .firstOrNull;
      if (found == null && line.barcode != null) {
        return Failure(
          ApiError(
            ApiErrorType.notFound,
            statusCode: 404,
            code: ApiCodes.productNotFound,
            message: 'لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.',
            fieldErrors: {
              'items.$i.barcode': const [
                'لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.',
              ],
            },
          ),
        );
      }
      if (found == null) {
        fields['items.$i.product_id'] = ['المنتج غير موجود.'];
      } else {
        final unit = line.productUnitId == null
            ? found.units.where((u) => u.barcode == line.barcode).firstOrNull ??
                  found.baseUnit
            : found.unit(line.productUnitId);
        if (unit == null && line.productUnitId != null) {
          fields['items.$i.product_unit_id'] = ['الوحدة غير موجودة.'];
        }
        products.add((found, unit));
      }
    }
    if (fields.isNotEmpty) {
      return Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: ApiCodes.validationFailed,
          message: fields.values.first.first,
          fieldErrors: fields,
        ),
      );
    }
    final id = _purchases.map((p) => p.id).fold(0, (a, b) => a > b ? a : b) + 1;
    final at = request.purchasedAt ?? DateTime.now();
    final lines = <PurchaseItemModel>[];
    for (final (i, line) in request.items.indexed) {
      final (p, unit) = products[i];
      final added = _added[p.id] =
          (_added[p.id] ?? 0) + line.quantity * (unit?.factor ?? 1);
      lines.add(_line(p.id, line.quantity, p.stockQuantity + added, unit));
    }
    final purchase = _purchase(
      id,
      supplier: request.supplierName.trim(),
      supplierInvoice: request.supplierInvoiceNumber,
      notes: request.notes,
      at: DateTime.utc(at.year, at.month, at.day),
      currency: request.currency,
      items: lines,
    );
    _purchases.insert(0, purchase);
    return Success(purchase);
  }

  /// A list row: no lines, like Laravel.
  static PurchaseModel _row(PurchaseModel p) => PurchaseModel(
    id: p.id,
    purchaseNumber: p.purchaseNumber,
    status: p.status,
    statusLabel: p.statusLabel,
    supplierName: p.supplierName,
    supplierInvoiceNumber: p.supplierInvoiceNumber,
    purchasedAt: p.purchasedAt,
    currency: p.currency,
    exchangeRate: p.exchangeRate,
    itemsCount: p.itemsCount,
    totalQuantity: p.totalQuantity,
    notes: p.notes,
    user: p.user,
    cancelledBy: p.cancelledBy,
    cancelledAt: p.cancelledAt,
    createdAt: p.createdAt,
  );

  int _nextItem = 1;

  PurchaseItemModel _line(
    int productId,
    int quantity,
    int stockAfter, [
    ProductUnitModel? unit,
  ]) {
    final p = _catalog.firstWhere((p) => p.id == productId);
    return PurchaseItemModel(
      id: _nextItem++,
      productId: p.id,
      productName: p.name,
      productCode: p.productCode,
      barcode: p.barcode,
      quantity: quantity,
      productUnitId: unit?.id,
      unitName: unit?.name,
      unitFactor: unit?.factor ?? 1,
      stockQuantityNow: stockAfter,
    );
  }

  PurchaseModel _purchase(
    int id, {
    required String supplier,
    required DateTime at,
    required List<PurchaseItemModel> items,
    MoneyCurrency currency = MoneyCurrency.usd,
    String? supplierInvoice,
    String? notes,
    bool cancelled = false,
  }) => PurchaseModel(
    id: id,
    purchaseNumber: 'PUR-202612-${'$id'.padLeft(5, '0')}',
    status: cancelled ? PurchaseStatus.cancelled : PurchaseStatus.finalized,
    statusLabel: cancelled ? 'ملغاة' : 'مُدخلة للمستودع',
    supplierName: supplier,
    supplierInvoiceNumber: supplierInvoice,
    purchasedAt: at,
    currency: currency,
    exchangeRate: MoneyValue.parse(fakeUsdToSyp, Currency.syp),
    itemsCount: items.length,
    totalQuantity: items.fold(0, (sum, i) => sum + i.quantity * i.unitFactor),
    notes: notes,
    user: const PersonRefModel(id: 2, name: 'رامي الحلبي'),
    cancelledBy: cancelled
        ? const PersonRefModel(id: 1, name: 'المدير العام')
        : null,
    cancelledAt: cancelled ? at.add(const Duration(hours: 3)) : null,
    items: items,
    createdAt: at,
  );

  void _seed() {
    if (!_catalog.any((p) => p.id == 1) || !_catalog.any((p) => p.id == 61)) {
      return;
    }
    _purchases.addAll([
      _purchase(
        3,
        supplier: 'مستودع الشام',
        at: DateTime.utc(2026, 12, 17),
        currency: MoneyCurrency.syp,
        items: [_line(63, 24, 64)],
      ),
      _purchase(
        2,
        supplier: 'شركة النور للمستلزمات',
        supplierInvoice: 'N-220',
        at: DateTime.utc(2026, 12, 15),
        items: [_line(3, 5, 25)],
        cancelled: true,
      ),
      _purchase(
        1,
        supplier: 'شركة الأمل للتجهيزات الطبية',
        supplierInvoice: 'A-7781',
        notes: 'بضاعة الشهر',
        at: DateTime.utc(2026, 12, 10),
        items: [_line(1, 100, 140), _line(61, 10, 58)],
      ),
    ]);
  }
}
