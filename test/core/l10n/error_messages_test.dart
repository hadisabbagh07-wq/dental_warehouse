import 'dart:ui';

import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  test('a super admin sees the dashboard-only message', () {
    expect(
      l10n.errorMessage(AuthRepo.dashboardOnlyError),
      'هذا الحساب مخصص للوحة التحكم',
    );
  });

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
