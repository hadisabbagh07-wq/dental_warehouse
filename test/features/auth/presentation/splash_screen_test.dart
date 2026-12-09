import 'package:dental_warehouse/core/design_system/components/error_state.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:dental_warehouse/features/auth/presentation/splash/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_component.dart';
import '../../../helpers/test_app.dart';
import 'auth_test_scope.dart';

void main() {
  testWidgets('shows the app mark while the session is restored', (
    tester,
  ) async {
    final h = AuthHarness(token: 'fake-token-1');
    final slow = FakeAuthRepository(
      tokens: h.tokens,
      latency: const Duration(milliseconds: 300),
    );
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        overrides: [...h.overrides.take(1), authRepositoryOverride(slow)],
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
      testScope(
        overrides: h.overrides,
        child: screenHost(const SplashScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);

    h.repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SplashScreen)),
    );
    expect(container.read(sessionControllerProvider).value, isNotNull);
    expect(find.byType(ErrorState), findsNothing);
  });

  testWidgets('a server error explains what happened', (tester) async {
    final h = AuthHarness(token: 'fake-token-1');
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(
        overrides: [
          ...h.overrides,
          sessionControllerProvider.overrideWith(_FailingSession.new),
        ],
        child: screenHost(const SplashScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('تعذّر التحقق من تسجيل الدخول'), findsOneWidget);
    expect(find.text('حدث خطأ غير متوقع. حاول مرة أخرى.'), findsOneWidget);
  });
}

class _FailingSession extends SessionController {
  @override
  Future<Never> build() async => throw StateError('boom');
}
