import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../features/invoices/repo/sales_contract_test.dart' show admin;
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/unit_products.dart';

final ProductUnitModel _piece = unitProduct.unit(1)!;
final ProductUnitModel _box = unitProduct.unit(2)!;
final ProductUnitModel _carton = unitProduct.unit(3)!;

void main() {
  late FakeSalesRepo server;
  late FakeCatalogRepo catalog;
  late SaleDraftCubit cubit;

  SaleDraftReady ready() => cubit.state as SaleDraftReady;
  List<(String?, int)> lines() => [
    for (final i in ready().invoice.items) (i.unitName, i.quantity),
  ];
  InvoiceItemModel line(String unit) =>
      ready().invoice.items.singleWhere((i) => i.unitName == unit);

  setUp(() async {
    server = FakeSalesRepo(
      user: () => admin,
      catalog: [unitProduct],
      latency: Duration.zero,
    );
    catalog = FakeCatalogRepo(seed: [unitProduct], latency: Duration.zero);
    cubit = SaleDraftCubit(
      server,
      SaleDraftIdStore(FakeCachingServices()),
      userId: admin.id.value,
      catalog: catalog,
    );
    await cubit.open();
  });
  tearDown(() => cubit.close());

  test('each unit has its line; the same unit again adds to it', () async {
    await cubit.addProduct(1, unit: _piece);
    await cubit.addProduct(1, unit: _box);
    await cubit.addProduct(1, unit: _box);
    expect(lines(), [('قطعة', 1), ('علبة', 2)]);
  });

  test('a line switches its unit', () async {
    await cubit.addProduct(1, unit: _piece);
    await cubit.setLineUnit(line('قطعة').id, _box);
    expect(lines(), [('علبة', 1)]);
    expect(ready().error, isNull);
  });

  test('a unit already on the invoice: the server says why', () async {
    await cubit.addProduct(1, unit: _piece);
    await cubit.addProduct(1, unit: _box);
    await cubit.setLineUnit(line('قطعة').id, _box);
    expect(lines(), [('قطعة', 1), ('علبة', 1)]);
    expect(ready().error?.code, ApiCodes.unitAlreadyInInvoice);
    expect(ready().failedAction, SaleAction.unit);
  });

  test('unit_changed: the message first; doing it again sends the unit '
      'along', () async {
    await cubit.addProduct(1, unit: _box);
    final box = line('علبة');
    server.changedUnits.add(box.id);
    await cubit.setLineTier(box.id, PriceTier.second);
    expect(ready().error?.code, ApiCodes.unitChanged);
    expect(line('علبة').priceTier, PriceTier.first);
    await cubit.setLineTier(box.id, PriceTier.second);
    expect(ready().error, isNull);
    expect(line('علبة').priceTier, PriceTier.second);
  });

  test('the product of a line, to choose a unit; offline it says so', () async {
    await cubit.addProduct(1, unit: _piece);
    expect((await cubit.productOf(line('قطعة').id))?.units, hasLength(3));
    expect(ready().busy, isFalse);
    catalog.offline = true;
    expect(await cubit.productOf(line('قطعة').id), isNull);
    expect(ready().error?.type, ApiErrorType.network);
    expect(ready().busy, isFalse);
  });

  test('the discount warning compares with the price of the box', () async {
    await cubit.addProduct(1, unit: _box);
    final box = line('علبة');
    expect(
      await cubit.priceWarningFor(box, MoneyValue.parse('80', Currency.usd)),
      isNull,
    );
    expect(
      await cubit.priceWarningFor(box, MoneyValue.parse('45', Currency.usd)),
      isA<PriceWarning>(),
    );
  });

  test('a carton starts on the only price it has', () {
    expect(_carton.startTier, PriceTier.first);
    expect(_carton.priceOf(PriceTier.second), isNull);
  });
}
