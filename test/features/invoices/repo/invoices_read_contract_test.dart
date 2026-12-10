import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_invoices.dart';

/// The read side, returns and corrections, run against both
/// implementations. Every interface is the same object.
typedef ReadHarness = ({
  InvoiceReader reader,
  ReturnCreator returns,
  PaymentCorrector corrector,
  InvoiceAuditReader audit,
  FakeInvoicesRepo server,
  FakeProductsRepo catalog,
  FakeLaravelInvoices? wire,
  void Function({required bool offline}) setOffline,
});

typedef ReadFactory = ReadHarness Function(Set<Permission> permissions);

/// Seeded history (clock 2026-12-09 10:00 UTC): today S-000499 (Laila,
/// USD credit) and S-000500 (cash); yesterday S-000497 (Ahmad, partial,
/// 2 × 585,000, paid 900,000) and S-000498 (cash, 4 units, one returned);
/// older S-000496 and S-000495.
final today = DateTime(2026, 12, 9);
final yesterday = DateTime(2026, 12, 8);

const ahmad = CustomerId(3);
const laila = CustomerId(2);
const composite = ProductId(1);

({FakeInvoicesRepo server, FakeProductsRepo catalog}) _fakeServer(
  Set<Permission> permissions,
) {
  Future<Set<Permission>> lookup() async => permissions;
  final catalog = FakeProductsRepo(permissions: lookup, latency: Duration.zero);
  final server = FakeInvoicesRepo(
    permissions: lookup,
    catalog: catalog,
    latency: Duration.zero,
    clock: () => DateTime.utc(2026, 12, 9, 10),
    createdByName: () => 'سامر الخطيب',
  );
  return (server: server, catalog: catalog);
}

void main() {
  runReadContract('FakeInvoicesRepo', (permissions) {
    final f = _fakeServer(permissions);
    return (
      reader: f.server,
      returns: f.server,
      corrector: f.server,
      audit: f.server,
      server: f.server,
      catalog: f.catalog,
      wire: null,
      setOffline: ({required offline}) => f.server.offline = offline,
    );
  });

  runReadContract('InvoicesRepoImpl', (permissions) {
    final f = _fakeServer(permissions);
    final adapter = FakeLaravelInvoices(f.server);
    final dio = RequestConfiguration.createDio(
      config: AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'https://api.example.com',
        useFakeData: false,
      ),
      tokens: InMemoryTokenService('1|t'),
      adapter: adapter,
      retryBackoff: Duration.zero,
    );
    final repo = InvoicesRepoImpl(InvoicesWebServices(dio));
    return (
      reader: repo,
      returns: repo,
      corrector: repo,
      audit: repo,
      server: f.server,
      catalog: f.catalog,
      wire: adapter,
      setOffline: ({required offline}) => adapter.offline = offline,
    );
  });
}

List<String> numbers(ApiResult<InvoicePageModel> r) => [
  for (final i in r.dataOrNull!.invoices) i.number,
];

void runReadContract(String name, ReadFactory create) {
  final worker = defaultPermissionsFor(Role.worker);
  final admin = defaultPermissionsFor(Role.admin);

  Future<InvoiceDetailsModel> details(ReadHarness h, int id) async =>
      (await h.reader.details(SaleInvoiceId(id))).dataOrNull!;

  group('$name read contract', () {
    group('list', () {
      test('today by default, newest first', () async {
        final r = await create(worker).reader
            .list(InvoiceListQueryModel(day: today));
        expect(numbers(r), ['S-000500', 'S-000499']);
        expect(r.dataOrNull!.hasMore, isFalse);
        final laila499 = r.dataOrNull!.invoices[1];
        expect(laila499.customer?.name, 'د. ليلى حداد');
        expect(laila499.currency, Currency.usd);
        expect(laila499.paymentType, PaymentType.credit);
        expect(laila499.returnStatus, ReturnStatus.none);
        expect(r.dataOrNull!.invoices.first.customer, isNull);
      });

      test('another day; a partly returned invoice says so', () async {
        final r = await create(worker).reader
            .list(InvoiceListQueryModel(day: yesterday));
        expect(numbers(r), ['S-000498', 'S-000497']);
        expect(r.dataOrNull!.invoices.first.returnStatus, ReturnStatus.partial);
      });

      test('D8: a search by number or customer covers every date', () async {
        final reader = create(worker).reader;
        expect(
          numbers(
            await reader.list(
              InvoiceListQueryModel(day: today, text: 'S-000495'),
            ),
          ),
          ['S-000495'],
        );
        expect(
          numbers(
            await reader.list(InvoiceListQueryModel(day: today, text: 'ليلى')),
          ),
          ['S-000499', 'S-000495'],
        );
        expect(
          (await reader.list(InvoiceListQueryModel(day: today, text: 'لا أحد')))
              .dataOrNull!
              .invoices,
          isEmpty,
        );
      });

      test('payment type and return status filters', () async {
        final reader = create(worker).reader;
        expect(
          numbers(
            await reader.list(
              InvoiceListQueryModel(
                day: yesterday,
                types: const {PaymentType.partial},
              ),
            ),
          ),
          ['S-000497'],
        );
        expect(
          numbers(
            await reader.list(
              InvoiceListQueryModel(
                day: yesterday,
                statuses: const {ReturnStatus.partial},
              ),
            ),
          ),
          ['S-000498'],
        );
        expect(
          numbers(
            await reader.list(
              InvoiceListQueryModel(
                day: today,
                text: 'S-0004',
                types: const {PaymentType.cash, PaymentType.credit},
              ),
            ),
          ),
          ['S-000499', 'S-000498', 'S-000496', 'S-000495'],
        );
      });

      test('the impl sends the day only when not searching', () async {
        final h = create(worker);
        final wire = h.wire;
        if (wire == null) return;
        await h.reader.list(
          InvoiceListQueryModel(
            day: today,
            types: const {PaymentType.cash},
            statuses: const {ReturnStatus.full},
          ),
        );
        final q = wire.requests.last.queryParameters;
        expect(q['date'], '2026-12-09');
        expect(q['type[]'], ['cash']);
        expect(q['status[]'], ['returned']);
        expect(q.containsKey('q'), isFalse);
        await h.reader.list(InvoiceListQueryModel(day: today, text: ' 497 '));
        final s = wire.requests.last.queryParameters;
        expect(s['q'], '497');
        expect(s.containsKey('date'), isFalse);
      });

      test('offline is a network error; no permission is 403', () async {
        final h = create(worker)..setOffline(offline: true);
        expect(
          (await h.reader.list(InvoiceListQueryModel(day: today)))
              .errorOrNull
              ?.type,
          ApiErrorType.network,
        );
        expect(
          (await create(const {}).reader
                  .list(InvoiceListQueryModel(day: today)))
              .errorOrNull
              ?.type,
          ApiErrorType.permission,
        );
      });
    });

    group('details', () {
      test('what is still owed, lines and returns', () async {
        final h = create(worker);
        final partial = await details(h, 497);
        expect(partial.invoice.total, const Money.syp(1170000));
        expect(partial.invoice.paid, const Money.syp(900000));
        expect(partial.remainingDebt, const Money.syp(270000));
        expect(partial.lines.single.returnedQuantity, 0);
        expect(partial.returns, isEmpty);
        expect(partial.corrected, isFalse);

        final returned = await details(h, 498);
        expect(returned.lines.single.returnedQuantity, 1);
        expect(returned.returnStatus, ReturnStatus.partial);
        final r = returned.returns.single;
        expect(r.number, 'R-000030');
        expect(r.debtReduction, const Money.syp(0));
        expect(r.cashRefund, returned.invoice.lines.single.unitPrice);
      });

      test('a missing invoice is notFound', () async {
        expect(
          (await create(worker).reader.details(const SaleInvoiceId(9999)))
              .errorOrNull
              ?.type,
          ApiErrorType.notFound,
        );
      });
    });

    group('createReturn', () {
      test('debt first, then cash; stock and debt follow', () async {
        final h = create(worker);
        final line = (await details(h, 497)).lines.single.lineId;
        final stock = h.catalog.peek(composite)!.stockQuantity;
        final r = (await h.returns.createReturn(const SaleInvoiceId(497), [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'r1')).dataOrNull!;
        expect(r.number, 'R-000031');
        expect(r.amount, const Money.syp(585000));
        expect(r.debtReduction, const Money.syp(270000));
        expect(r.cashRefund, const Money.syp(315000));
        expect(r.createdByName, 'سامر الخطيب');
        expect(h.catalog.peek(composite)!.stockQuantity, stock + 1);
        expect(
          h.server.debtOf(ahmad, Currency.syp),
          const Money.syp(400000 - 270000),
        );
        final after = await details(h, 497);
        expect(after.remainingDebt, const Money.syp(0));
        expect(after.returnStatus, ReturnStatus.partial);
        expect(after.returns.single, r);
      });

      test('two returns, then nothing is left to return', () async {
        final h = create(worker);
        const id = SaleInvoiceId(497);
        final line = (await details(h, 497)).lines.single.lineId;
        await h.returns.createReturn(id, [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'r1');
        final second = (await h.returns.createReturn(id, [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'r2')).dataOrNull!;
        expect(second.debtReduction, const Money.syp(0));
        expect(second.cashRefund, const Money.syp(585000));
        expect((await details(h, 497)).returnStatus, ReturnStatus.full);

        final error = (await h.returns.createReturn(id, [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'r3')).errorOrNull!;
        expect(error.type, ApiErrorType.validation);
        expect(error.statusCode, 422);
        expect(error.code, ReturnErrorCodes.invalidReturn);
        expect(error.fieldCodes, {
          'lines.0.quantity': ReturnErrorCodes.overReturn,
        });
      });

      test('over-return is refused and changes nothing', () async {
        final h = create(worker);
        final line = (await details(h, 498)).lines.single.lineId;
        final stock = h.catalog.peek(const ProductId(11))!.stockQuantity;
        final error = (await h.returns.createReturn(const SaleInvoiceId(498), [
          (lineId: line, quantity: 4),
        ], idempotencyKey: 'r')).errorOrNull!;
        expect(
          error.fieldCodes['lines.0.quantity'],
          ReturnErrorCodes.overReturn,
        );
        expect(h.catalog.peek(const ProductId(11))!.stockQuantity, stock);
        expect((await details(h, 498)).returns, hasLength(1));
      });

      test('nothing picked is refused', () async {
        final error = (await create(worker).returns.createReturn(
          const SaleInvoiceId(497),
          const [],
          idempotencyKey: 'r',
        )).errorOrNull!;
        expect(error.fieldCodes, {'lines': ReturnErrorCodes.nothingPicked});
      });

      test('a credit invoice: the whole amount comes off the debt', () async {
        final h = create(worker);
        final d = await details(h, 499);
        final r = (await h.returns.createReturn(const SaleInvoiceId(499), [
          (lineId: d.lines.single.lineId, quantity: 1),
        ], idempotencyKey: 'r')).dataOrNull!;
        expect(r.amount.currency, Currency.usd);
        expect(r.debtReduction, d.invoice.total);
        expect(r.cashRefund, const Money.usdCents(0));
        expect(
          h.server.debtOf(laila, Currency.usd),
          const Money.usdCents(65000) - d.invoice.total,
        );
      });

      test('the same key returns once', () async {
        final h = create(worker);
        final line = (await details(h, 498)).lines.single.lineId;
        final stock = h.catalog.peek(const ProductId(11))!.stockQuantity;
        final first = await h.returns.createReturn(const SaleInvoiceId(498), [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'same');
        final again = await h.returns.createReturn(const SaleInvoiceId(498), [
          (lineId: line, quantity: 1),
        ], idempotencyKey: 'same');
        expect(again.dataOrNull, first.dataOrNull);
        expect(h.catalog.peek(const ProductId(11))!.stockQuantity, stock + 1);
        expect((await details(h, 498)).lines.single.returnedQuantity, 2);
      });

      test('without createReturn the server answers 403', () async {
        final h = create(const {Permission.createSalesInvoice});
        final error = (await h.returns.createReturn(const SaleInvoiceId(497), [
          (lineId: 1, quantity: 1),
        ], idempotencyKey: 'r')).errorOrNull!;
        expect(error.type, ApiErrorType.permission);
        expect(error.statusCode, 403);
      });

      test('the impl sends the Idempotency-Key', () async {
        final h = create(worker);
        final wire = h.wire;
        if (wire == null) return;
        await h.returns.createReturn(const SaleInvoiceId(497), [
          (lineId: 1, quantity: 1),
        ], idempotencyKey: 'key-9');
        final sent = wire.requests.last;
        expect(sent.method, 'POST');
        expect(sent.path, '/sales-invoices/497/returns');
        expect(sent.headers['Idempotency-Key'], 'key-9');
      });
    });

    group('correctPayment and audit', () {
      test('partial to credit: debt grows by what was paid', () async {
        final h = create(admin);
        final d = (await h.corrector.correctPayment(
          const SaleInvoiceId(497),
          const PaymentPlan.credit(),
          reason: ' دفع بشيك مرتجع ',
          idempotencyKey: 'c1',
        )).dataOrNull!;
        expect(d.invoice.paymentType, PaymentType.credit);
        expect(d.invoice.paid, const Money.syp(0));
        expect(d.remainingDebt, const Money.syp(1170000));
        expect(d.corrected, isTrue);
        expect(
          h.server.debtOf(ahmad, Currency.syp),
          const Money.syp(400000 + 900000),
        );
        final entry = (await h.audit.audit(const SaleInvoiceId(497)))
            .dataOrNull!
            .single;
        expect(entry.reason, 'دفع بشيك مرتجع');
        expect(entry.byName, 'سامر الخطيب');
        expect(entry.before.type, PaymentType.partial);
        expect(entry.before.paid, const Money.syp(900000));
        expect(entry.after.type, PaymentType.credit);
        expect(entry.after.debtAdded, const Money.syp(1170000));
      });

      test('to partial with a paid amount', () async {
        final h = create(admin);
        final d = (await h.corrector.correctPayment(
          const SaleInvoiceId(499),
          const PaymentPlan.partial(Money.usdCents(1000)),
          reason: 'دفع جزء',
          idempotencyKey: 'c',
        )).dataOrNull!;
        expect(d.invoice.paid, const Money.usdCents(1000));
        expect(d.remainingDebt, d.invoice.total - const Money.usdCents(1000));
        expect(
          h.server.debtOf(laila, Currency.usd),
          const Money.usdCents(65000 - 1000),
        );
      });

      test('the refusals carry codes', () async {
        final c = create(admin).corrector;
        Future<Map<String, String>> codes(
          int id,
          PaymentPlan plan, [
          String reason = 'سبب',
        ]) async {
          final e = (await c.correctPayment(
            SaleInvoiceId(id),
            plan,
            reason: reason,
            idempotencyKey: 'k$id$reason${plan.type.name}',
          )).errorOrNull!;
          expect(e.statusCode, 422);
          expect(e.code, ReturnErrorCodes.invalidCorrection);
          return e.fieldCodes;
        }

        expect(await codes(497, const PaymentPlan.credit(), '  '), {
          'reason': ReturnErrorCodes.reasonRequired,
        });
        expect(
          await codes(498, const PaymentPlan.credit()),
          containsPair('invoice', ReturnErrorCodes.hasReturns),
        );
        expect(await codes(500, const PaymentPlan.cash()), {
          'payment.type': ReturnErrorCodes.unchanged,
        });
        expect(await codes(496, const PaymentPlan.credit()), {
          'customer_id': ReturnErrorCodes.customerRequired,
        });
        expect(
          await codes(497, const PaymentPlan.partial(Money.syp(1170000))),
          {'payment.paid_minor': ReturnErrorCodes.paidInvalid},
        );
      });

      test('the same key corrects once', () async {
        final h = create(admin);
        for (var i = 0; i < 2; i++) {
          await h.corrector.correctPayment(
            const SaleInvoiceId(497),
            const PaymentPlan.cash(),
            reason: 'خطأ في الإدخال',
            idempotencyKey: 'once',
          );
        }
        expect(
          (await h.audit.audit(const SaleInvoiceId(497))).dataOrNull,
          hasLength(1),
        );
        expect(
          h.server.debtOf(ahmad, Currency.syp),
          const Money.syp(400000 - 270000),
        );
      });

      test('a worker gets 403 for correction and audit', () async {
        final h = create(worker);
        expect(
          (await h.corrector.correctPayment(
            const SaleInvoiceId(497),
            const PaymentPlan.cash(),
            reason: 'سبب',
            idempotencyKey: 'k',
          )).errorOrNull?.statusCode,
          403,
        );
        expect(
          (await h.audit.audit(const SaleInvoiceId(497))).errorOrNull?.type,
          ApiErrorType.permission,
        );
      });

      test('an invoice without corrections has an empty audit', () async {
        expect(
          (await create(admin).audit.audit(const SaleInvoiceId(500)))
              .dataOrNull,
          isEmpty,
        );
      });
    });
  });
}
