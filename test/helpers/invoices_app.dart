import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'test_app.dart';

/// The invoices backend with switches for the screen states: [failure]
/// fails every read; while [gate] is set every read waits for it.
/// [lists] records every query the list asked for.
final class ScriptedInvoiceReader implements InvoiceReader {
  new(this.inner);

  final FakeInvoicesRepo inner;
  ApiError? failure;
  Completer<void>? gate;

  /// Every list answers with no invoices.
  bool empty = false;
  final List<InvoiceListQueryModel> lists = [];

  /// How many times the details were read.
  int detailReads = 0;

  Future<ApiResult<T>> _run<T>(Future<ApiResult<T>> Function() call) async {
    if (gate case final g?) await g.future;
    if (failure case final f?) return Failure(f);
    return await call();
  }

  @override
  Future<ApiResult<InvoicePageModel>> list(InvoiceListQueryModel query) {
    lists.add(query);
    return _run(
      () async => empty
          ? const Success(
              InvoicePageModel(invoices: [], page: 1, hasMore: false),
            )
          : await inner.list(query),
    );
  }

  @override
  Future<ApiResult<InvoiceDetailsModel>> details(SaleInvoiceId id) {
    detailReads++;
    return _run(() => inner.details(id));
  }
}

/// Pumps the app signed in with [token] (clock 2026-12-09 10:15 UTC, so
/// today's seeded sales are S-000499 and S-000500) and opens [location]:
/// with [push], over the invoices list so it has a back button.
Future<ScriptedInvoiceReader> pumpInvoicesApp(
  WidgetTester tester, {
  String token = workerToken,
  String location = '/invoices',
  bool dark = false,
  double textScale = 1,
  void Function(ScriptedInvoiceReader reader)? setup,
  bool push = false,
}) async {
  tester.usePhoneScreen();
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final harness = AuthHarness(token: token);
  final app = testScope(
    auth: harness,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    child: const App(),
  );
  final reader = ScriptedInvoiceReader(
    sl<InvoiceCreator>() as FakeInvoicesRepo,
  );
  sl.registerSingleton<InvoiceReader>(reader);
  setup?.call(reader);
  await tester.pumpWidget(app);
  await settle(tester);
  if (push) {
    appRouter(tester).go('/invoices');
    await settle(tester);
    unawaited(appRouter(tester).push<Object?>(location));
  } else {
    appRouter(tester).go(location);
  }
  await settle(tester);
  return reader;
}
