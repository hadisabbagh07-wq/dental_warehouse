import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/auth/ui/screens/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/auth_harness.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/test_app.dart';

void main() {
  testWidgets('shows the app mark while the session is restored', (
    tester,
  ) async {
    final h = AuthHarness(token: 'fake-token-1');
    final slow = FakeAuthRepo(
      tokens: h.tokens,
      latency: const Duration(milliseconds: 300),
    );
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        auth: h.withRepo(slow),
        child: screenHost(const SplashScreen()),
      ),
    );
    expect(find.text('مستودع الأسنان'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('جارٍ التحقق من تسجيل الدخول')),
      findsOne,
    );
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('offline shows the offline state, and retry recovers', (
    tester,
  ) async {
    final h = AuthHarness(token: 'fake-token-1')..repo.offline = true;
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(auth: h, child: screenHost(const SplashScreen())),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);

    h.repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    await tester.pump();
    expect(h.session.state.user, isNotNull);
    expect(find.byType(ErrorState), findsNothing);
  });

  testWidgets('a server error explains what happened', (tester) async {
    final h = AuthHarness(token: 'fake-token-1');
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        auth: h.withRepo(_FailingRepo()),
        child: screenHost(const SplashScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('تعذّر التحقق من تسجيل الدخول'), findsOneWidget);
    expect(find.text('حدث خطأ غير متوقع. حاول مرة أخرى.'), findsOneWidget);
  });
}

/// Restoring fails with an error that is neither offline nor a server
/// message.
final class _FailingRepo implements AuthRepo {
  @override
  Future<ApiResult<AppUserModel?>> currentUser() async =>
      const Failure(ApiError(ApiErrorType.unknown, cause: 'boom'));

  @override
  Future<ApiResult<AppUserModel>> login(Credentials credentials) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> logout() => throw UnimplementedError();
}
