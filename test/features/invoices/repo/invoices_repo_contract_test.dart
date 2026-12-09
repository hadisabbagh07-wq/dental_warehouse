import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_invoices.dart';

/// `creator` and `credit` are the same object, seen through each
/// interface. `server` is the fake that decides (the repo itself for the
/// fake, the one behind the HTTP adapter for the impl).
typedef Harness = ({
  InvoiceCreator creator,
  CustomerCreditRepo credit,
  FakeInvoicesRepo server,
  FakeProductsRepo catalog,
  void Function({required bool offline}) setOffline,
});

typedef Factory = Harness Function(Set<Permission> permissions);

final rate = ExchangeRate(13000);

/// Composite A2: stock 40, retail $45.00, student $40.00, cost $32.00.
const composite = ProductId(1);

/// Composite A3: stock 6.
const lowStock = ProductId(2);

const laila = CustomerId(2);

({FakeInvoicesRepo server, FakeProductsRepo catalog}) fakeServer(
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
  runContract('FakeInvoicesRepo', (permissions) {
    final f = fakeServer(permissions);
    return (
      creator: f.server,
      credit: f.server,
      server: f.server,
      catalog: f.catalog,
      setOffline: ({required offline}) => f.server.offline = offline,
    );
  });

  runContract('InvoicesRepoImpl', (permissions) {
    final f = fakeServer(permissions);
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
      creator: repo,
      credit: repo,
      server: f.server,
      catalog: f.catalog,
      setOffline: ({required offline}) => adapter.offline = offline,
    );
  });
}

Money syp(int usdCents) => rate.toSyp(Money.usdCents(usdCents));

NewSaleModel sale({
  Currency currency = Currency.syp,
  PaymentPlan payment = const PaymentPlan.cash(),
  CustomerId? customer,
  List<NewSaleLineModel>? lines,
}) => NewSaleModel(
  currency: currency,
  tier: PriceTier.retail,
  rate: rate,
  payment: payment,
  customerId: customer,
  lines:
      lines ??
      [
        NewSaleLineModel(
          productId: composite,
          quantity: 2,
          unitPrice: syp(4500),
          basePrice: syp(4500),
        ),
      ],
);

NewSaleLineModel line(
  ProductId id, {
  required int quantity,
  required Money unit,
  Money? base,
}) => NewSaleLineModel(
  productId: id,
  quantity: quantity,
  unitPrice: unit,
  basePrice: base ?? unit,
);

void runContract(String name, Factory create) {
  final worker = defaultPermissionsFor(Role.worker);
  final admin = defaultPermissionsFor(Role.admin);

  group('$name contract', () {
    group('createSale', () {
      test(
        'a cash sale without a customer is saved and lowers stock',
        () async {
          final h = create(worker);
          final saved = (await h.creator.createSale(
            sale(),
            idempotencyKey: 'k-1',
          )).dataOrNull!;
          expect(saved.number, 'S-000501');
          expect(saved.createdAt, DateTime.utc(2026, 12, 9, 10));
          expect(saved.currency, Currency.syp);
          expect(saved.tier, PriceTier.retail);
          expect(saved.rate, rate);
          expect(saved.paymentType, PaymentType.cash);
          expect(saved.customer, isNull);
          expect(saved.createdByName, 'سامر الخطيب');
          expect(saved.total, const Money.syp(1170000));
          expect(saved.paid, saved.total);
          expect(saved.debtAdded, const Money.syp(0));
          final l = saved.lines.single;
          expect(l.name, 'كومبوزيت ضوئي فيلتك Z350 XT لون A2');
          expect(l.unit, 'محقنة');
          expect(l.unitPrice, const Money.syp(585000));
          expect(l.total, const Money.syp(1170000));
          expect(l.overridden, isFalse);
          expect(h.catalog.peek(composite)!.stockQuantity, 38);
        },
      );

      test('the same key returns the same invoice, saved once', () async {
        final h = create(worker);
        final first = await h.creator.createSale(sale(), idempotencyKey: 'k');
        final again = await h.creator.createSale(sale(), idempotencyKey: 'k');
        expect(again.dataOrNull, first.dataOrNull);
        expect(h.catalog.peek(composite)!.stockQuantity, 38);

        final other = await h.creator.createSale(sale(), idempotencyKey: 'k2');
        expect(other.dataOrNull!.number, 'S-000502');
        expect(h.catalog.peek(composite)!.stockQuantity, 36);
      });

      test('a partial USD sale adds the remainder to the debt', () async {
        final h = create(worker);
        final saved = (await h.creator.createSale(
          sale(
            currency: Currency.usd,
            customer: laila,
            payment: const PaymentPlan.partial(Money.usdCents(5000)),
            lines: [
              line(composite, quantity: 3, unit: const Money.usdCents(4500)),
            ],
          ),
          idempotencyKey: 'k',
        )).dataOrNull!;
        expect(saved.total, const Money.usdCents(13500));
        expect(saved.paid, const Money.usdCents(5000));
        expect(saved.debtAdded, const Money.usdCents(8500));
        expect(saved.paymentType, PaymentType.partial);
        expect(saved.customer?.name, 'د. ليلى حداد');
        expect(
          h.server.debtOf(laila, Currency.usd),
          const Money.usdCents(65000 + 8500),
        );
        final status = (await h.credit.creditStatus(
          laila,
          Currency.usd,
        )).dataOrNull!;
        expect(status.headroom, const Money.usdCents(15000 - 8500));
      });

      test('a credit sale puts the whole total on the debt', () async {
        final h = create(worker);
        final saved = (await h.creator.createSale(
          sale(customer: laila, payment: const PaymentPlan.credit()),
          idempotencyKey: 'k',
        )).dataOrNull!;
        expect(saved.paid, const Money.syp(0));
        expect(saved.debtAdded, saved.total);
        expect(h.server.debtOf(laila, Currency.syp), saved.total);
      });

      test('an overridden line keeps the server base price', () async {
        final h = create(worker);
        final saved = (await h.creator.createSale(
          sale(
            lines: [
              line(
                composite,
                quantity: 1,
                unit: const Money.syp(560000),
                base: const Money.syp(1),
              ),
            ],
          ),
          idempotencyKey: 'k',
        )).dataOrNull!;
        final l = saved.lines.single;
        expect(l.unitPrice, const Money.syp(560000));
        expect(l.basePrice, const Money.syp(585000), reason: 'server snapshot');
        expect(l.overridden, isTrue);
      });

      test('below cost is refused without figures; nothing is saved', () async {
        final h = create(worker);
        final error = (await h.creator.createSale(
          sale(
            lines: [
              line(composite, quantity: 1, unit: const Money.syp(585000)),
              line(composite, quantity: 1, unit: syp(3199)),
            ],
          ),
          idempotencyKey: 'k',
        )).errorOrNull!;
        expect(error.type, ApiErrorType.validation);
        expect(error.statusCode, 422);
        expect(error.code, SaleErrorCodes.invalidSale);
        final rejection = SaleRejectionModel.of(error)!;
        expect(rejection.lines, {
          1: {SaleLineProblem.belowCost},
        });
        expect(rejection.messages['lines.1.unit_price_minor'], [
          'السعر أقل من المسموح',
        ]);
        expect(h.catalog.peek(composite)!.stockQuantity, 40);
      });

      test('at cost is allowed; below cost with sellBelowCost too', () async {
        expect(
          (await create(worker).creator.createSale(
            sale(lines: [line(composite, quantity: 1, unit: syp(3200))]),
            idempotencyKey: 'k',
          )).isSuccess,
          isTrue,
        );
        expect(admin, contains(Permission.sellBelowCost));
        expect(
          (await create(admin).creator.createSale(
            sale(lines: [line(composite, quantity: 1, unit: syp(100))]),
            idempotencyKey: 'k',
          )).isSuccess,
          isTrue,
        );
      });

      test('more than the stock is refused per line', () async {
        final h = create(worker);
        final error = (await h.creator.createSale(
          sale(lines: [line(lowStock, quantity: 7, unit: syp(4500))]),
          idempotencyKey: 'k',
        )).errorOrNull!;
        final rejection = SaleRejectionModel.of(error)!;
        expect(rejection.lines, {
          0: {SaleLineProblem.insufficientStock},
        });
        expect(rejection.messages['lines.0.quantity'], [
          'الكمية أكبر من المتوفر (6)',
        ]);
      });

      test('a missing product and a zero quantity are refused', () async {
        final error = (await create(worker).creator.createSale(
          sale(
            lines: [
              line(const ProductId(9999), quantity: 1, unit: syp(100)),
              line(composite, quantity: 0, unit: syp(4500)),
            ],
          ),
          idempotencyKey: 'k',
        )).errorOrNull!;
        expect(SaleRejectionModel.of(error)!.lines, {
          0: {SaleLineProblem.productNotFound},
          1: {SaleLineProblem.invalidQuantity},
        });
      });

      test(
        'credit and partial need a customer; paid must be < total',
        () async {
          final creator = create(worker).creator;
          final credit = SaleRejectionModel.of(
            (await creator.createSale(
              sale(payment: const PaymentPlan.credit()),
              idempotencyKey: 'k',
            )).errorOrNull!,
          )!;
          expect(credit.customerRequired, isTrue);
          expect(credit.paidInvalid, isFalse);

          final partial = SaleRejectionModel.of(
            (await creator.createSale(
              sale(
                customer: laila,
                payment: const PaymentPlan.partial(Money.syp(1170000)),
              ),
              idempotencyKey: 'k',
            )).errorOrNull!,
          )!;
          expect(partial.paidInvalid, isTrue);
          expect(partial.customerRequired, isFalse);
        },
      );

      test('a changed rate is a 409 rate_changed conflict', () async {
        final h = create(worker);
        h.server.serverRate = 13500;
        final error = (await h.creator.createSale(
          sale(),
          idempotencyKey: 'k',
        )).errorOrNull!;
        expect(error.type, ApiErrorType.conflict);
        expect(error.statusCode, 409);
        expect(error.code, SaleErrorCodes.rateChanged);
        expect(SaleRejectionModel.of(error)!.rateChanged, isTrue);
        expect(h.catalog.peek(composite)!.stockQuantity, 40);
      });

      test(
        'a refused attempt is not remembered: fixed, the key saves',
        () async {
          final h = create(worker);
          final refused = await h.creator.createSale(
            sale(lines: [line(lowStock, quantity: 7, unit: syp(4500))]),
            idempotencyKey: 'k',
          );
          expect(refused.isSuccess, isFalse);
          final saved = await h.creator.createSale(
            sale(lines: [line(lowStock, quantity: 6, unit: syp(4500))]),
            idempotencyKey: 'k',
          );
          expect(saved.dataOrNull!.lines.single.quantity, 6);
          expect(h.catalog.peek(lowStock)!.stockQuantity, 0);
        },
      );

      test('without createSalesInvoice the server answers 403', () async {
        final error = (await create(
          const {},
        ).creator.createSale(sale(), idempotencyKey: 'k')).errorOrNull!;
        expect(error.type, ApiErrorType.permission);
        expect(error.statusCode, 403);
      });

      test('offline is a network error and saves nothing', () async {
        final h = create(worker)..setOffline(offline: true);
        expect(
          (await h.creator.createSale(
            sale(),
            idempotencyKey: 'k',
          )).errorOrNull?.type,
          ApiErrorType.network,
        );
        expect(h.catalog.peek(composite)!.stockQuantity, 40);
      });
    });

    group('creditStatus', () {
      test('a worker sees the headroom only', () async {
        final status = (await create(
          worker,
        ).credit.creditStatus(laila, Currency.usd)).dataOrNull!;
        expect(status.hasLimit, isTrue);
        expect(status.headroom, const Money.usdCents(15000));
        expect(status.limit, isNull);
      });

      test('an admin also sees the limit', () async {
        final status = (await create(
          admin,
        ).credit.creditStatus(laila, Currency.usd)).dataOrNull!;
        expect(status.limit, const Money.usdCents(80000));
      });

      test('no limit in a currency; already over the limit', () async {
        final credit = create(worker).credit;
        final sypStatus = (await credit.creditStatus(
          laila,
          Currency.syp,
        )).dataOrNull!;
        expect(sypStatus.hasLimit, isFalse);
        expect(sypStatus.headroom, isNull);
        final over = (await credit.creditStatus(
          const CustomerId(5),
          Currency.usd,
        )).dataOrNull!;
        expect(over.headroom, const Money.usdCents(-2000));
      });

      test('a missing customer is notFound; offline is network', () async {
        final h = create(worker);
        expect(
          (await h.credit.creditStatus(
            const CustomerId(999),
            Currency.usd,
          )).errorOrNull?.type,
          ApiErrorType.notFound,
        );
        h.setOffline(offline: true);
        expect(
          (await h.credit.creditStatus(laila, Currency.usd)).errorOrNull?.type,
          ApiErrorType.network,
        );
      });

      test('without createSalesInvoice the server answers 403', () async {
        expect(
          (await create(
            const {},
          ).credit.creditStatus(laila, Currency.usd)).errorOrNull?.type,
          ApiErrorType.permission,
        );
      });
    });
  });
}
