import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show worker;

void main() {
  late FakeSalesRepo server;

  setUp(
    () => server = FakeSalesRepo(user: () => worker, latency: Duration.zero),
  );

  /// A draft with 2 of product 1, for customer [customer] (none: walk-in).
  Future<InvoiceModel> draft({int? customer}) async {
    final open = await server.open(OpenDraftRequest(customerId: customer));
    final id = open.dataOrNull!.id;
    return (await server.addItem(
      id,
      const AddItemRequest.product(1, quantity: 2),
    )).dataOrNull!;
  }

  test('full payment in SYP finalizes the draft', () async {
    final sale = await draft();
    final cubit = SaleCheckoutCubit(server);
    expect(cubit.state.canSave(sale), isTrue);
    await cubit.save(sale);
    final saved = cubit.state.saved!;
    expect(saved.isDraft, isFalse);
    expect(saved.id, sale.id);
    expect(saved.payment.due.syp.isZero, isTrue);
    expect(cubit.state.saving, isFalse);
  });

  test('partial needs a positive paid amount and a customer', () async {
    final walkIn = await draft();
    final cubit = SaleCheckoutCubit(server)..setMode(PaymentMode.partial);
    expect(cubit.state.needsCustomer(walkIn), isTrue);
    expect(cubit.state.canSave(walkIn), isFalse);

    final sale = await draft(customer: 2);
    expect(cubit.state.paidMissing, isTrue);
    cubit.setPaidText('abc');
    expect(cubit.state.paidError, AmountError.invalid);
    expect(cubit.state.canSave(sale), isFalse);
    cubit.setPaidText('0');
    expect(cubit.state.canSave(sale), isFalse);

    cubit.setPaidText('100,000');
    expect(cubit.state.paid, MoneyValue.parse(100000, Currency.syp));
    expect(cubit.state.canSave(sale), isTrue);
    await cubit.save(sale);
    final saved = cubit.state.saved!;
    expect(saved.payment.paid.syp, MoneyValue.parse(100000, Currency.syp));
    expect(saved.payment.due.syp.isZero, isFalse);
  });

  test('changing the currency reads the typed amount again', () {
    final cubit = SaleCheckoutCubit(server)
      ..setMode(PaymentMode.partial)
      ..setPaidText('12.5');
    expect(cubit.state.paidError, AmountError.tooManyDecimals);
    cubit.setCurrency(MoneyCurrency.usd);
    expect(cubit.state.paidError, isNull);
    expect(cubit.state.paid, MoneyValue.parse('12.5', Currency.usd));
  });

  test('debt in USD with a due date; the method is sent', () async {
    final sale = await draft(customer: 2);
    final cubit = SaleCheckoutCubit(server, currency: MoneyCurrency.usd)
      ..setMode(PaymentMode.debt)
      ..setMethod(PaymentMethod.bankTransfer)
      ..setDueDate(DateTime(2027, 1, 15));
    await cubit.save(sale);
    final saved = cubit.state.saved!;
    expect(saved.customer?.id, const CustomerId(2));
    expect(saved.payment.paid.usd.isZero, isTrue);
    expect(saved.payment.dueDate, DateTime(2027, 1, 15));
  });

  test('the receipt prints in the payment currency; a debt in USD', () {
    final cubit = SaleCheckoutCubit(server);
    expect(cubit.state.receiptCurrency, Currency.syp);
    cubit.setCurrency(MoneyCurrency.usd);
    expect(cubit.state.receiptCurrency, Currency.usd);
    cubit
      ..setCurrency(MoneyCurrency.syp)
      ..setMode(PaymentMode.partial);
    expect(cubit.state.receiptCurrency, Currency.syp);
    cubit.setMode(PaymentMode.debt);
    expect(cubit.state.receiptCurrency, Currency.usd);
  });

  test('a refused finalize keeps the sheet open with the error', () async {
    final sale = await draft(customer: 2);
    final cubit = SaleCheckoutCubit(server)
      ..setMode(PaymentMode.partial)
      // More than the total: the server refuses it.
      ..setPaidText('999,999,999');
    await cubit.save(sale);
    expect(cubit.state.saved, isNull);
    expect(cubit.state.error?.type, ApiErrorType.validation);
    expect(cubit.state.saving, isFalse);
  });

  test('offline: the error, and the finalize is not retried', () async {
    final sale = await draft();
    server.offline = true;
    final cubit = SaleCheckoutCubit(server);
    await cubit.save(sale);
    expect(cubit.state.error?.type, ApiErrorType.network);
    server.offline = false;
    // Still a draft on the server: nothing was sent again behind the user.
    expect((await server.draft(sale.id)).dataOrNull?.isDraft, isTrue);
  });
}
