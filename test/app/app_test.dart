import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

Widget _app(Flavor flavor) =>
    testScope(config: fakeConfig(flavor), child: const App());

void main() {
  testWidgets('starts in Arabic, right-to-left, on the home screen', (
    tester,
  ) async {
    await tester.pumpWidget(_app(Flavor.dev));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('ar'));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('مستودع الأسنان'), findsOneWidget);
    expect(find.text('الواجهة الرئيسية قيد الإنشاء'), findsOneWidget);
  });

  testWidgets('dev shows the gallery link, prod does not', (tester) async {
    await tester.pumpWidget(_app(Flavor.dev));
    await tester.pumpAndSettle();
    expect(find.text('عرض مكتبة المكوّنات'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(Flavor.prod));
    await tester.pumpAndSettle();
    expect(find.text('عرض مكتبة المكوّنات'), findsNothing);
  });

  testWidgets('dev gallery link opens /gallery', (tester) async {
    await tester.pumpWidget(_app(Flavor.dev));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض مكتبة المكوّنات'));
    // The gallery shows live spinners, so it never settles; pump instead.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('مكتبة المكوّنات'), findsOneWidget);
  });

  testWidgets('prod has no /gallery route', (tester) async {
    await tester.pumpWidget(_app(Flavor.prod));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    final router = container.read(routerProvider)..go('/gallery');
    await tester.pumpAndSettle();
    expect(find.text('مكتبة المكوّنات'), findsNothing);
    expect(router.routerDelegate.currentConfiguration.isEmpty, isTrue);
  });
}
