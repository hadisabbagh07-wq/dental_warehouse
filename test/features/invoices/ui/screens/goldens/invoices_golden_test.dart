@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/invoices_app.dart';

/// Invoices list and invoice details for each role, light and dark, plus
/// a filtered list, an empty day and details at text scale 1.3. These
/// images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    String token = workerToken,
    String location = '/invoices',
    bool dark = false,
    double textScale = 1,
    void Function(ScriptedInvoiceReader reader)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpInvoicesApp(
      tester,
      token: token,
      location: location,
      dark: dark,
      textScale: textScale,
      setup: setup,
      push: location != '/invoices',
    );
    await act?.call();
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('list $role $theme', (tester) async {
        await golden(
          tester,
          'invoices_list_${role}_$theme',
          token: token,
          dark: dark,
        );
      });

      testWidgets('details with returns $role $theme', (tester) async {
        await golden(
          tester,
          'invoice_details_returns_${role}_$theme',
          token: token,
          location: '/invoices/498',
          dark: dark,
        );
      });
    }
  }

  // D8: a search by customer across every date, with a type chip on.
  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('list filtered $theme', (tester) async {
      await golden(
        tester,
        'invoices_list_filtered_$theme',
        dark: dark,
        act: () async {
          await tester.enterText(find.byType(TextField).first, 'ليلى');
          await tester.tap(find.text('دين').first);
          await settle(tester);
        },
      );
    });
  }

  testWidgets('list empty today', (tester) async {
    await golden(
      tester,
      'invoices_list_empty_today',
      setup: (r) => r.empty = true,
    );
  });

  testWidgets('list offline', (tester) async {
    await golden(
      tester,
      'invoices_list_offline',
      setup: (r) => r.failure = const ApiError(ApiErrorType.network),
    );
  });

  // A partial sale: what is still owed, as an Admin sees it.
  testWidgets('details partial admin light', (tester) async {
    await golden(
      tester,
      'invoice_details_partial_admin_light',
      token: adminToken,
      location: '/invoices/497',
    );
  });

  testWidgets('details text scale 1.3', (tester) async {
    await golden(
      tester,
      'invoice_details_scale_1_3',
      location: '/invoices/500',
      textScale: 1.3,
    );
  });
}
