@Tags(['golden'])
library;

import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart';

/// Customers screens for each role, light and dark, plus every list state
/// and the form at text scale 1.3. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> golden(
    WidgetTester tester,
    String name, {
    String token = workerToken,
    String location = '/customers',
    bool dark = false,
    double textScale = 1,
    bool empty = false,
    void Function(ScriptedCustomersRepo repo)? setup,
    Future<void> Function()? act,
  }) async {
    await pumpCustomersApp(
      tester,
      token: token,
      location: location,
      dark: dark,
      textScale: textScale,
      seed: empty ? const [] : null,
      setup: setup,
      push: location != '/customers',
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
          'customers_list_${role}_$theme',
          token: token,
          dark: dark,
        );
      });

      testWidgets('details $role $theme', (tester) async {
        await golden(
          tester,
          'customer_details_${role}_$theme',
          token: token,
          location: '/customers/2',
          dark: dark,
        );
      });

      testWidgets('add form $role $theme', (tester) async {
        await golden(
          tester,
          'customer_form_add_${role}_$theme',
          token: token,
          location: '/customers/new',
          dark: dark,
        );
      });
    }
  }

  // The bottom of the form: credit limits only for Admin.
  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    testWidgets('add form bottom $role', (tester) async {
      await golden(
        tester,
        'customer_form_add_${role}_light_bottom',
        token: token,
        location: '/customers/new',
        act: () async {
          await tester.drag(
            find.byType(ListView).first,
            const Offset(0, -1200),
          );
          await settle(tester);
        },
      );
    });
  }

  testWidgets('edit form admin light', (tester) async {
    await golden(
      tester,
      'customer_form_edit_admin_light',
      token: adminToken,
      location: '/customers/2/edit',
    );
  });

  testWidgets('add form admin text 1.3', (tester) async {
    await golden(
      tester,
      'customer_form_add_admin_light_text130',
      token: adminToken,
      location: '/customers/new',
      textScale: 1.3,
    );
  });

  testWidgets('form validation errors', (tester) async {
    await golden(
      tester,
      'customer_form_errors_light',
      location: '/customers/new',
      act: () async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -900));
        await tester.pump();
        await tester.tap(find.text('حفظ الزبون'));
        await settle(tester);
        await tester.drag(find.byType(ListView).first, const Offset(0, 900));
        await settle(tester);
      },
    );
  });

  testWidgets('list loading', (tester) async {
    final gate = Completer<void>();
    addTearDown(gate.complete);
    await golden(
      tester,
      'customers_list_loading_light',
      setup: (repo) => repo.gate = gate,
    );
  });

  testWidgets('list empty', (tester) async {
    await golden(
      tester,
      'customers_list_empty_admin_light',
      token: adminToken,
      empty: true,
    );
  });

  testWidgets('list no results', (tester) async {
    await golden(
      tester,
      'customers_list_no_results_light',
      act: () async {
        await tester.enterText(find.byType(TextField), 'سمير');
        await settle(tester);
      },
    );
  });

  testWidgets('list error', (tester) async {
    await golden(
      tester,
      'customers_list_error_light',
      setup: (repo) => repo.failure = serverError,
    );
  });

  testWidgets('list offline', (tester) async {
    await golden(
      tester,
      'customers_list_offline_light',
      setup: (repo) => repo.failure = networkError,
    );
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('delete dialog $theme', (tester) async {
      await golden(
        tester,
        'customer_delete_dialog_$theme',
        token: adminToken,
        location: '/customers/2',
        dark: dark,
        act: () async {
          await tester.scrollUntilVisible(
            find.text('حذف الزبون'),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(find.text('حذف الزبون'));
          await settle(tester);
        },
      );
    });
  }

  testWidgets('details not found', (tester) async {
    await golden(
      tester,
      'customer_details_not_found_light',
      location: '/customers/999',
    );
  });

  testWidgets('details offline dark', (tester) async {
    await golden(
      tester,
      'customer_details_offline_dark',
      location: '/customers/2',
      dark: true,
      setup: (repo) => repo.failure = networkError,
    );
  });
}
