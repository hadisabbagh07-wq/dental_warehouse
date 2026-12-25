import 'dart:ui';

import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/sale_error_text.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';

/// The error the app builds from a collection example.
ApiError _error(String name) {
  final f = apiFixture('15_error_codes_reference/$name');
  final options = RequestOptions(path: f.path);
  return ErrorHandler.handle(
    DioException.badResponse(
      statusCode: f.status,
      requestOptions: options,
      response: Response<Object?>(
        requestOptions: options,
        statusCode: f.status,
        data: f.response,
      ),
    ),
  );
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  test('a super admin sees the dashboard-only message', () {
    expect(
      l10n.errorMessage(AuthRepo.dashboardOnlyError),
      'هذا الحساب مخصص للوحة التحكم',
    );
  });

  test('a stopped account has its own copy, whatever the server says', () {
    final error = _error(
      'account_disabled_403_the_account_was_deactivated__account_disabled_403',
    );
    expect(error.code, ApiCodes.accountDisabled);
    expect(l10n.errorMessage(error), 'تم إيقاف هذا الحساب');
    expect(
      l10n.errorMessage(AuthRepo.accountDisabledError),
      'تم إيقاف هذا الحساب',
    );
  });

  for (final (code, name) in const [
    (
      ApiCodes.invoiceEmpty,
      'invoice_empty_422_finalize_a_draft_without_items__invoice_empty_422',
    ),
    (
      ApiCodes.invoiceHasPayments,
      'invoice_has_payments_422_cancel_an_invoice_that_still_has_payments__'
          'invoice_has_payments_422',
    ),
    (
      ApiCodes.priceTierDraftOnly,
      'price_tier_draft_only_422_price_tier_on_a_final_invoice__'
          'price_tier_draft_only_422',
    ),
  ]) {
    test('$code shows the server message, on a sale too', () {
      final error = _error(name);
      final sent = apiResponse('15_error_codes_reference/$name')['message'];
      expect(error.code, code);
      expect(l10n.errorMessage(error), sent);
      expect(saleErrorText(l10n, error), sent);
      for (final action in SaleAction.values) {
        expect(saleErrorText(l10n, error, action: action), sent);
      }
    });
  }

  test('the server message is shown for 401 invalid_credentials', () {
    expect(
      l10n.errorMessage(
        const ApiError(
          ApiErrorType.unauthorized,
          code: ApiCodes.invalidCredentials,
          message: 'بيانات الدخول غير صحيحة.',
        ),
      ),
      'بيانات الدخول غير صحيحة.',
    );
  });

  test('without a message the copy comes from the type', () {
    expect(
      l10n.errorMessage(const ApiError(ApiErrorType.network)),
      l10n.noConnectionTryAgain,
    );
    expect(
      l10n.errorMessage(const ApiError(ApiErrorType.server)),
      l10n.serverError,
    );
    expect(
      l10n.errorMessage(const ApiError(ApiErrorType.unauthorized)),
      l10n.unexpectedError,
    );
  });
}
