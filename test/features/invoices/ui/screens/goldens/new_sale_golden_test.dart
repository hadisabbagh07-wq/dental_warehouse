@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/sale_app.dart';
import '../../../../../helpers/sale_drafts.dart';

/// The new sale for each role, light and dark, plus every state. These
/// images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    String token = workerToken,
    bool dark = false,
    double textScale = 1,
    SaleDraftModel? draft,
    bool keepRestoredBanner = false,
    void Function(SaleApp app)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpSaleApp(
      tester,
      token: token,
      dark: dark,
      textScale: textScale,
      draft: draft,
      setup: setup,
    );
    if (draft != null && !keepRestoredBanner) {
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
    }
    await act?.call();
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('sale lines $role $theme', (tester) async {
        await golden(
          tester,
          'sale_lines_${role}_$theme',
          token: token,
          dark: dark,
          draft: savedDraft(
            lines: [
              draftLine(1, quantity: 2, price: const Money.syp(560000)),
              draftLine(2, quantity: 6),
              draftLine(11, quantity: 3),
            ],
            customer: laila,
          ),
        );
      });

      testWidgets('sale empty $role $theme', (tester) async {
        await golden(
          tester,
          'sale_empty_${role}_$theme',
          token: token,
          dark: dark,
        );
      });
    }
  }

  testWidgets('sale total and equivalent', (tester) async {
    await golden(
      tester,
      'sale_total_light',
      draft: savedDraft(),
      act: () => scrollTo(tester, find.text('الإجمالي')),
    );
  });

  testWidgets('sale in USD', (tester) async {
    await golden(
      tester,
      'sale_usd_light',
      draft: savedDraft(currency: Currency.usd),
      act: () => scrollTo(tester, find.text('الإجمالي')),
    );
  });

  testWidgets('sale price editor', (tester) async {
    await golden(
      tester,
      'sale_price_edit_light',
      draft: savedDraft(),
      act: () async {
        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await settle(tester);
      },
    );
  });

  testWidgets('sale admin override (sell below cost allowed)', (tester) async {
    await golden(
      tester,
      'sale_admin_override_dark',
      token: adminToken,
      dark: true,
      act: () async {
        await tester.enterText(find.byType(EditableText), 'CMP-101');
        await settle(tester);
        await tester.tap(find.text('كومبوزيت ضوئي فيلتك Z350 XT لون A2'));
        await settle(tester);
        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await settle(tester);
        await tester.enterText(find.byType(EditableText).last, '400000');
        await tester.tap(find.text('اعتماد السعر'));
        await settle(tester);
      },
    );
  });

  testWidgets('sale search results', (tester) async {
    await golden(
      tester,
      'sale_search_light',
      act: () async {
        await tester.enterText(find.byType(EditableText), 'كومبوزيت');
        await settle(tester);
      },
    );
  });

  testWidgets('sale search no results', (tester) async {
    await golden(
      tester,
      'sale_search_empty_light',
      act: () async {
        await tester.enterText(find.byType(EditableText), 'لا يوجد');
        await settle(tester);
      },
    );
  });

  testWidgets('sale restored draft', (tester) async {
    await golden(
      tester,
      'sale_restored_light',
      draft: savedDraft(customer: laila),
      keepRestoredBanner: true,
    );
  });

  testWidgets('sale restored draft, start new asks first', (tester) async {
    await golden(
      tester,
      'sale_discard_dialog_dark',
      dark: true,
      draft: savedDraft(),
      keepRestoredBanner: true,
      act: () async {
        await tester.tap(find.text('بدء فاتورة جديدة'));
        await settle(tester);
      },
    );
  });

  testWidgets('sale offline: last saved rate', (tester) async {
    await golden(
      tester,
      'sale_offline_rate_light',
      setup: (app) => app.rate.cachedAt = DateTime.utc(2026, 12, 8, 18),
    );
  });

  testWidgets('sale offline: no rate at all', (tester) async {
    await golden(
      tester,
      'sale_offline_dark',
      dark: true,
      setup: (app) => app.rate.failure = const ApiError(ApiErrorType.network),
    );
  });

  testWidgets('sale rate error', (tester) async {
    await golden(
      tester,
      'sale_rate_error_light',
      setup: (app) => app.rate.failure = const ApiError(
        ApiErrorType.server,
        statusCode: 500,
      ),
    );
  });

  testWidgets('sale at 1.3x text', (tester) async {
    await golden(
      tester,
      'sale_lines_light_text130',
      textScale: 1.3,
      draft: savedDraft(customer: laila),
    );
  });
}
