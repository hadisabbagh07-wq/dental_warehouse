import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

const _folder = '05_purchase_invoices_stock_in';

PurchaseModel _purchase(String name) =>
    PurchaseModel.fromJson(apiData('$_folder/$name')! as Map<String, Object?>);

MoneyValue _usd(String v) => MoneyValue.parse(v, Currency.usd);
MoneyValue _syp(String v) => MoneyValue.parse(v, Currency.syp);

void main() {
  test('every purchase in the collection parses', () {
    var count = 0;
    for (final f in allApiFixtures(folder: _folder)) {
      // Stock movements share the folder but are not purchases.
      if (f.path.contains('stock-movements')) continue;
      final data = f.response['data'];
      final rows = switch (data) {
        {'items': final List<Object?> items, 'pagination': _} => items,
        {'purchase_number': _} => [data],
        _ => const <Object?>[],
      };
      for (final row in rows.cast<Map<String, Object?>>()) {
        expect(PurchaseModel.fromJson(row).purchaseNumber, startsWith('PUR-'));
        count++;
      }
    }
    expect(count, greaterThan(6));
  });

  test('a created purchase: header, lines and stock now', () {
    final p = _purchase('create_purchase_invoice_admin__success_201');
    expect(p.id, 1);
    expect(p.status, PurchaseStatus.finalized);
    expect(p.statusLabel, 'مُدخلة للمستودع');
    expect(p.supplierName, 'شركة الأمل للتجهيزات الطبية');
    expect(p.supplierInvoiceNumber, 'A-7781');
    expect(p.purchasedAt, DateTime.parse('2026-12-17'));
    expect(p.currency, MoneyCurrency.usd);
    expect(p.exchangeRate, _syp('133'));
    expect(p.itemsCount, 2);
    expect(p.totalQuantity, 110);
    expect(p.user?.name, 'ريم (الريسبشن)');
    expect(p.items.map((i) => i.productCode), ['MED-001', 'BRC-001']);
    expect(p.items.first.quantity, 100);
    expect(p.items.first.stockQuantityNow, 318);
  });

  test('cost amounts are parsed only as optional (never shown)', () {
    final p = _purchase('show_purchase_invoice__admin_200');
    expect(p.total?.usd, _usd('160'));
    expect(p.items.first.unitCost?.usd, _usd('0.55'));
    final bare = PurchaseModel.fromJson({
      ...apiData('$_folder/show_purchase_invoice__admin_200')!
          as Map<String, Object?>,
      'total': null,
      'items': const [
        {'id': 1, 'product_id': 1, 'product_name': 'x', 'quantity': 1},
      ],
    });
    expect(bare.total, isNull);
    expect(bare.items.single.unitCost, isNull);
    expect(bare.items.single.lineTotal, isNull);
  });

  test('a list page has no lines', () {
    final page = PageData.fromJson(
      apiData('$_folder/list_purchase_invoices__admin_200')!
          as Map<String, Object?>,
      (row) => PurchaseModel.fromJson(row! as Map<String, Object?>),
    );
    expect(page.items, isNotEmpty);
    expect(page.items.every((p) => p.items.isEmpty), isTrue);
  });

  test('a cancelled purchase and an unknown status', () {
    final cancelled = _purchase(
      'cancel_purchase_invoice_super_admin__success_200',
    );
    expect(cancelled.status, PurchaseStatus.cancelled);
    expect(cancelled.cancelledAt, isNotNull);
    final unknown = PurchaseModel.fromJson({
      ...apiData('$_folder/show_purchase_invoice__admin_200')!
          as Map<String, Object?>,
      'status': 'draft',
    });
    expect(unknown.status, PurchaseStatus.unknown);
  });

  group('PurchaseRequest', () {
    test('the admin example body, product id and barcode lines', () {
      final request = PurchaseRequest(
        supplierName: 'شركة الأمل للتجهيزات الطبية',
        supplierInvoiceNumber: 'A-7781',
        currency: MoneyCurrency.usd,
        notes: 'بضاعة الشهر',
        items: [
          PurchaseLineRequest(
            productId: 1,
            quantity: 100,
            unitCost: _usd('0.55'),
          ),
          PurchaseLineRequest(
            barcode: '6291000000356',
            quantity: 10,
            unitCost: _usd('10.5'),
            firstPrice: _usd('16'),
            secondPrice: _usd('14.5'),
          ),
        ],
      );
      expect(
        request.toJson(),
        apiFixture('$_folder/create_purchase_invoice_admin__success_201')
            .requestBody,
      );
    });

    test('the SYP example body, cost update off', () {
      final request = PurchaseRequest(
        supplierName: 'مستودع الشام',
        currency: MoneyCurrency.syp,
        updateCostPrice: false,
        items: [
          PurchaseLineRequest(
            productId: 2,
            quantity: 24,
            unitCost: _syp('120'),
          ),
        ],
      );
      expect(
        request.toJson(),
        apiFixture(
          '$_folder/create_purchase_invoice_in_syp_super_admin__success_201',
        ).requestBody,
      );
    });

    test('update_cost_price is on by default; a date goes as YYYY-MM-DD', () {
      final json = PurchaseRequest(
        supplierName: 's',
        currency: MoneyCurrency.usd,
        purchasedAt: DateTime(2026, 12, 5),
        items: [
          PurchaseLineRequest(productId: 1, quantity: 1, unitCost: _usd('1')),
        ],
      ).toJson();
      expect(json['update_cost_price'], isTrue);
      expect(json['purchased_at'], '2026-12-05');
      expect(json.containsKey('supplier_invoice_number'), isFalse);
    });
  });
}
