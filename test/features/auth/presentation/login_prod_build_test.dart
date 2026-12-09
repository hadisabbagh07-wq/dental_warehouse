import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/presentation/login/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_component.dart';
import '../../../helpers/test_app.dart';
import 'auth_test_scope.dart';

/// The demo accounts must never appear in a prod build (main_prod.dart,
/// Flavor.prod), even if it were built with USE_FAKE_DATA=true by mistake.
void main() {
  final prodBuilds = <String, AppConfig>{
    'prod with the real API': AppConfig.resolve(
      flavor: Flavor.prod,
      apiBaseUrl: 'https://api.example.com',
      useFakeData: false,
    ),
    'prod with fake data': fakeConfig(Flavor.prod),
  };

  void expectNoDemoAccounts() {
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('حسابات تجريبية (نسخة التطوير فقط)'), findsNothing);
    expect(find.text('تعبئة حساب العامل'), findsNothing);
    expect(find.text('تعبئة حساب المدير'), findsNothing);
    expect(find.textContaining(DemoAccounts.workerEmail), findsNothing);
    expect(find.textContaining(DemoAccounts.adminEmail), findsNothing);
    expect(find.textContaining(DemoAccounts.workerPassword), findsNothing);
    expect(find.textContaining(DemoAccounts.adminPassword), findsNothing);
    // The normal login content is still there.
    expect(find.text('نسيت كلمة المرور؟ تواصل مع الإدارة'), findsOneWidget);
  }

  for (final MapEntry(key: name, value: config) in prodBuilds.entries) {
    testWidgets('$name: the whole app shows no demo accounts', (tester) async {
      tester.usePhoneScreen();
      await tester.pumpWidget(
        testScope(
          config: config,
          overrides: AuthHarness().overrides,
          child: const App(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expectNoDemoAccounts();
    });
  }

  testWidgets('control: the dev build with fake data does show them', (
    tester,
  ) async {
    tester.usePhoneScreen();
    await tester.pumpWidget(
      testScope(overrides: AuthHarness().overrides, child: const App()),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('تعبئة حساب العامل'), findsOneWidget);
    expect(find.text('تعبئة حساب المدير'), findsOneWidget);
  });
}
