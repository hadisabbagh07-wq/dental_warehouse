import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads line problems by index and flags by code', () {
    final rejection = SaleRejectionModel.of(
      const ApiError(
        ApiErrorType.validation,
        statusCode: 422,
        fieldErrors: {
          'lines.2.quantity': ['الكمية أكبر من المتوفر (3)'],
        },
        fieldCodes: {
          'lines.2.quantity': 'insufficient_stock',
          'lines.2.unit_price_minor': 'below_cost',
          'lines.0.product_id': 'product_not_found',
          'lines.1.quantity': 'invalid_quantity',
          'customer_id': 'customer_required',
          'payment.paid_minor': 'paid_invalid',
          'lines.x.quantity': 'insufficient_stock',
          'lines': 'no_lines',
          'lines.4.quantity': 'something_new',
        },
      ),
    )!;
    expect(rejection.lines, {
      0: {SaleLineProblem.productNotFound},
      1: {SaleLineProblem.invalidQuantity},
      2: {SaleLineProblem.insufficientStock, SaleLineProblem.belowCost},
    });
    expect(rejection.customerRequired, isTrue);
    expect(rejection.paidInvalid, isTrue);
    expect(rejection.rateChanged, isFalse);
    expect(rejection.messages['lines.2.quantity'], [
      'الكمية أكبر من المتوفر (3)',
    ]);
  });

  test('409 rate_changed', () {
    expect(
      SaleRejectionModel.of(
        const ApiError(ApiErrorType.conflict, code: 'rate_changed'),
      ),
      const SaleRejectionModel(rateChanged: true),
    );
  });

  test('anything else is not a sale rejection', () {
    for (final e in const [
      ApiError(ApiErrorType.network),
      ApiError(ApiErrorType.permission, statusCode: 403),
      ApiError(ApiErrorType.conflict, code: 'other'),
      ApiError(ApiErrorType.validation, message: 'no codes'),
    ]) {
      expect(SaleRejectionModel.of(e), isNull, reason: '$e');
    }
  });
}
