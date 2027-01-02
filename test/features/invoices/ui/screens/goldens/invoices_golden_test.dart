@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/invoices_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/invoices_app.dart';
import '../../../../../helpers/open_drafts.dart';
import '../../../../../helpers/print_fakes.dart';

/// Invoices list and invoice details on the Laravel invoices, for each
/// role, light and dark: searches by number and by customer, another
/// seller's invoice, a date range, empty, offline, a replaced invoice and
/// details at text scale 1.3. These images are the PR screenshots.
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
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).first, text);
    await settle(tester);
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

      testWidgets('details $role $theme', (tester) async {
        await golden(
          tester,
          'invoice_details_${role}_$theme',
          token: token,
          location: '/invoices/498',
          dark: dark,
        );
      });
    }
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('search by customer $theme', (tester) async {
      await golden(
        tester,
        'invoices_search_customer_$theme',
        dark: dark,
        act: () => search(tester, 'ليلى'),
      );
    });
  }

  testWidgets('search by number', (tester) async {
    await golden(
      tester,
      'invoices_search_number_light',
      act: () => search(tester, 'INV-202612-00498'),
    );
  });

  testWidgets("search: another worker's invoice", (tester) async {
    await golden(
      tester,
      'invoices_list_foreign_light',
      act: () => search(tester, 'INV-202612-00497'),
    );
  });

  testWidgets("details: another worker's invoice", (tester) async {
    await golden(
      tester,
      'invoice_details_foreign_light',
      location: '/invoices/497',
    );
  });

  testWidgets('list with a date range', (tester) async {
    await golden(
      tester,
      'invoices_list_range_light',
      act: () async {
        final cubit = tester
            .element(
              find
                  .descendant(
                    of: find.byType(InvoicesScreen),
                    matching: find.byType(Scaffold),
                  )
                  .first,
            )
            .read<InvoicesListCubit>();
        await cubit.setRange(DateTime(2026, 12, 7), DateTime(2026, 12, 8));
      },
    );
  });

  testWidgets('list empty', (tester) async {
    await golden(tester, 'invoices_list_empty', setup: (r) => r.empty = true);
  });

  testWidgets('the debts of every customer', (tester) async {
    await golden(
      tester,
      'invoices_debts_light',
      token: adminToken,
      act: () async {
        await tester.tap(find.text('الديون'));
        await settle(tester);
      },
    );
  });

  testWidgets('list offline', (tester) async {
    await golden(
      tester,
      'invoices_list_offline',
      setup: (r) => r.failure = const ApiError(ApiErrorType.network),
    );
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('open drafts $theme', (tester) async {
      final reader = await pumpInvoicesApp(tester, dark: dark);
      final (older, _) = await seedDrafts(reader.inner);
      await sl<SaleDraftCubit>().switchTo(older);
      await tester.tap(find.text('المسودات'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(App),
        matchesGoldenFile('open_drafts_$theme.png'),
      );
    });
  }

  testWidgets('open drafts empty', (tester) async {
    await golden(
      tester,
      'open_drafts_empty_light',
      location: '/invoices/drafts',
    );
  });

  for (final (name, type) in [
    ('offline', ApiErrorType.network),
    ('error', ApiErrorType.server),
  ]) {
    testWidgets('open drafts $name', (tester) async {
      await golden(
        tester,
        'open_drafts_${name}_light',
        location: '/invoices/drafts',
        setup: (r) => r.failure = ApiError(type),
      );
    });
  }

  // Another worker's partly paid sale, as an Admin sees it.
  testWidgets('details partial admin light', (tester) async {
    await golden(
      tester,
      'invoice_details_partial_admin_light',
      token: adminToken,
      location: '/invoices/499',
    );
  });

  testWidgets('details replaced', (tester) async {
    await golden(
      tester,
      'invoice_details_replaced_light',
      location: '/invoices/494',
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

  testWidgets('details admin text scale 1.3: two buttons on one row', (
    tester,
  ) async {
    await golden(
      tester,
      'invoice_details_admin_scale_1_3',
      token: adminToken,
      location: '/invoices/501',
      textScale: 1.3,
    );
  });

  testWidgets('"إعادة الطباعة" of an invoice with a debt left', (tester) async {
    await pumpInvoicesApp(tester, location: '/invoices/498', push: true);
    await sl<PrinterSettingsStore>().save(
      const PrinterSettings(usb: counterPrinter),
    );
    await tester.tap(find.text('إعادة الطباعة'));
    await settle(tester);
    await expectLater(
      find.byType(App),
      matchesGoldenFile('reprint_copies_light.png'),
    );
    await tester.tap(find.text('نسخة واحدة'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(App),
      matchesGoldenFile('receipt_reprint_light.png'),
    );
  });
}
