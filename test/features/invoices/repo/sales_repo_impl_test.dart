import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_adapter.dart';
import '../../../helpers/server_names.dart';

/// The repo answering with one collection fixture.
(SalesRepoImpl, FakeAdapter) _answering(String fixture) {
  final f = apiFixture(fixture);
  final adapter = FakeAdapter(status: f.status, body: f.response);
  return (SalesRepoImpl(SalesWebServices(dioFor(adapter))), adapter);
}

ApiError _error(ApiResult<Object?> r) => r.errorOrNull!;

void main() {
  group('a line without a category_key (its category has none)', () {
    const fixture = '08_invoice_sale_flow/2_add_product__success_201';
    Map<String, Object?> withoutKey(Map<String, Object?> body) {
      final data = body['data']! as Map<String, Object?>;
      final items = data['items']! as List<Object?>;
      (items.single! as Map<String, Object?>)['category_key'] = null;
      return body;
    }

    Future<InvoiceItemModel> lineWith(List<ProductModel> cached) async {
      final f = apiFixture(fixture);
      final repo = SalesRepoImpl(
        SalesWebServices(
          dioFor(FakeAdapter(status: f.status, body: withoutKey(f.response))),
        ),
        cachedProducts: () => cached,
      );
      final invoice = await repo.invoice(13);
      return invoice.dataOrNull!.items.single;
    }

    test('it comes from the cached product with the same id', () async {
      final productId = (await lineWith(const [])).productId;
      final json = fakeCatalog.firstWhere((p) => p.id == 61).toJson();
      final cached = ProductModel.fromJson({...json, 'id': productId});
      final line = await lineWith([cached]);
      expect(line.categoryKey, 'pharmacists');
      expect(line.priceLabels, PriceLabelSet.pharmacistPublic);
    });

    test("the server's price names come from the cached product, also when "
        'the line has its own key', () async {
      final f = apiFixture(fixture);
      final product = fakeCatalog.firstWhere((p) => p.id == 61).toJson();
      const names = ServerPriceNames(
        set: PriceLabelSet.pharmacistPublic,
        first: 'صيدلية',
        second: 'زبون',
      );
      final body = f.response;
      final data = body['data']! as Map<String, Object?>;
      final items = data['items']! as List<Object?>;
      final item = items.single! as Map<String, Object?>;
      item['category_key'] = 'pharmacists';
      final repo = SalesRepoImpl(
        SalesWebServices(dioFor(FakeAdapter(status: f.status, body: body))),
        cachedProducts: () => [
          serverNamed(
            ProductModel.fromJson({...product, 'id': item['product_id']}),
            first: 'صيدلية',
            second: 'زبون',
          ),
        ],
      );
      final line = (await repo.invoice(13)).dataOrNull!.items.single;
      expect(line.categoryKey, 'pharmacists');
      expect(line.priceLabels, names);
    });

    test('a product the device has not seen keeps the last-resort '
        'names', () async {
      final line = await lineWith(const []);
      expect(line.categoryKey, isNull);
      expect(line.priceLabels, PriceLabelSet.fallback);
    });
  });

  group('collection errors become typed ApiErrors', () {
    test('worker price edit: 403 forbidden', () async {
      final (repo, _) = _answering(
        '08_invoice_sale_flow/10_adjust_prices_admin__role_not_allowed_403',
      );
      final e = _error(
        await repo.editPrices(
          13,
          const EditPricesRequest(currency: MoneyCurrency.syp, items: []),
        ),
      );
      expect(e.type, ApiErrorType.permission);
      expect(e.code, ApiCodes.forbidden);
    });

    test('not enough stock: insufficient_stock on quantity', () async {
      final (repo, _) = _answering(
        '08_invoice_sale_flow/2_add_product__not_enough_stock_422',
      );
      final e = _error(
        await repo.addItem(13, const AddItemRequest.product(4, quantity: 3)),
      );
      expect(e.type, ApiErrorType.validation);
      expect(e.code, ApiCodes.insufficientStock);
      expect(e.fieldErrors.keys, contains('quantity'));
    });

    test("another worker's invoice by number: 403", () async {
      final (repo, _) = _answering(
        '08_invoice_sale_flow/find_invoice_by_number__worker_not_his_invoice_403',
      );
      expect(
        _error(await repo.byNumber('INV-202612-00016')).code,
        ApiCodes.forbidden,
      );
    });

    test('unknown number: 404 not_found', () async {
      final (repo, _) = _answering(
        '08_invoice_sale_flow/find_invoice_by_number__not_found_404',
      );
      final e = _error(await repo.byNumber('INV-1'));
      expect(e.type, ApiErrorType.notFound);
      expect(e.code, ApiCodes.notFound);
    });

    test("worker item return, another seller's draft cancel: 403", () async {
      final (returns, _) = _answering(
        '09_returns_new_invoice/2_tap_item_to_return__role_not_allowed_403',
      );
      expect(
        _error(await returns.returnItem(14, 37, quantity: 1)).code,
        ApiCodes.forbidden,
      );
      final (cancel, _) = _answering(
        '08_invoice_sale_flow/cancel_own_draft__another_worker_s_draft_403',
      );
      expect(_error(await cancel.cancel(13)).code, ApiCodes.forbidden);
    });

    test('reissuing a replaced invoice: invoice_replaced', () async {
      final (repo, _) = _answering(
        '09_returns_new_invoice/3_issue_the_new_invoice__old_invoice_again_422',
      );
      final e = _error(
        await repo.reissue(
          14,
          const ReissueRequest(settlement: ReturnSettlement.storeCredit),
        ),
      );
      expect(e.code, ApiCodes.invoiceReplaced);
      expect(e.fieldErrors.keys, contains('invoice'));
    });

    test('paying more than due: amount_exceeds_due on amount', () async {
      final (repo, _) = _answering(
        '10_payments_debts/pay_invoice__more_than_due_422',
      );
      final e = _error(
        await repo.pay(
          16,
          PayInvoiceRequest(
            amount: MoneyValue.parse('5', Currency.usd),
            currency: MoneyCurrency.usd,
          ),
        ),
      );
      expect(e.code, ApiCodes.amountExceedsDue);
      expect(e.fieldErrors.keys, contains('amount'));
    });

    for (final name in [
      for (final f in allApiFixtures(folder: '15_error_codes_reference'))
        if (const [
          'customer_required',
          'below_cost',
          'return_window_closed',
          'draft_not_found',
        ].any((code) => f.name.endsWith('__${code}_${f.status}')))
          f.name.split('/').last,
    ]) {
      test('error reference: $name', () async {
        final (repo, _) = _answering('15_error_codes_reference/$name');
        final expected =
            (apiFixture('15_error_codes_reference/$name').response['data']!
                as Map<String, Object?>)['error_code'];
        expect(_error(await repo.cancel(1)).code, expected);
      });
    }
  });

  group('requests', () {
    test('paths and methods of the draft flow', () async {
      final (repo, adapter) = _answering(
        '08_invoice_sale_flow/2_add_product__success_201',
      );
      await repo.open(const OpenDraftRequest(customerId: 11));
      await repo.addItem(13, const AddItemRequest.product(4, quantity: 3));
      await repo.changeQuantity(13, 33, 4);
      await repo.removeItem(13, 33);
      await repo.update(13, const UpdateDraftRequest(customerId: 2));
      await repo.finalize(
        13,
        const FinalizeRequest(
          paymentMode: PaymentMode.full,
          paymentCurrency: MoneyCurrency.syp,
        ),
      );
      await repo.cancel(13);
      expect(
        [for (final r in adapter.requests) '${r.method} ${r.uri.path}'],
        [
          'POST /invoices/draft',
          'POST /invoices/13/items',
          'PATCH /invoices/draft/13/items/33',
          'DELETE /invoices/draft/13/items/33',
          'PATCH /invoices/13',
          'POST /invoices/13/finalize',
          'POST /invoices/13/cancel',
        ],
      );
      expect(adapter.requests[2].data, {'quantity': 4});
      expect(adapter.requests[4].data, {'customer_id': 2});
    });

    test('a number is one encoded path segment', () async {
      final (repo, adapter) = _answering(
        '08_invoice_sale_flow/find_invoice_by_number__success_200',
      );
      await repo.byNumber(' INV-2026/12 ');
      expect(adapter.lastRequest!.uri.path, '/invoices/number/INV-2026%2F12');
    });

    test('returns, reissue, payments and account paths', () async {
      final (repo, adapter) = _answering(
        '10_payments_debts/customer_account__success_200',
      );
      await repo.returnItem(14, 37);
      await repo.returnsOf(14);
      await repo.account(const CustomerId(2));
      expect(
        [for (final r in adapter.requests) '${r.method} ${r.uri.path}'],
        [
          'POST /invoices/14/items/37/return',
          'GET /invoices/14/returns',
          'GET /customers/2/account',
        ],
      );
      expect(adapter.requests.first.data, isEmpty, reason: 'all that is left');
    });

    test('a failed write is never sent twice', () async {
      final adapter = FakeAdapter(error: DioExceptionType.connectionError);
      final repo = SalesRepoImpl(SalesWebServices(dioFor(adapter)));
      final result = await repo.finalize(
        13,
        const FinalizeRequest(
          paymentMode: PaymentMode.full,
          paymentCurrency: MoneyCurrency.usd,
        ),
      );
      expect(result.errorOrNull?.type, ApiErrorType.network);
      expect(adapter.calls, 1);
    });

    test('an answer without data is an error, never a crash', () async {
      final adapter = FakeAdapter(
        body: {'success': true, 'code': 200, 'message': '', 'data': null},
      );
      final repo = SalesRepoImpl(SalesWebServices(dioFor(adapter)));
      expect((await repo.invoice(1)).errorOrNull?.type, ApiErrorType.unknown);
    });
  });
}
