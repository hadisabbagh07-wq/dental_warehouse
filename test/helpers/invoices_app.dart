import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'test_app.dart';

/// The Laravel invoices (the fake server) with switches for the screen
/// states: [failure] fails every read; while [gate] is set every read
/// waits for it; [empty] makes every list empty. [queries] records what
/// the list asked for.
final class ScriptedInvoiceReader implements InvoiceReader {
  new(this.inner);

  final FakeSalesRepo inner;
  ApiError? failure;
  Completer<void>? gate;
  bool empty = false;
  final List<InvoicesQueryRequest> queries = [];

  /// How many times one invoice was read.
  int invoiceReads = 0;

  Future<ApiResult<T>> _run<T>(Future<ApiResult<T>> Function() call) async {
    if (gate case final g?) await g.future;
    if (failure case final f?) return Failure(f);
    return await call();
  }

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) {
    queries.add(query);
    return _run(
      () async => empty
          ? const Success(
              PageData(
                items: [],
                pagination: Pagination(
                  currentPage: 1,
                  lastPage: 1,
                  perPage: 15,
                  total: 0,
                ),
              ),
            )
          : await inner.invoices(query),
    );
  }

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) {
    invoiceReads++;
    return _run(() => inner.invoice(id));
  }

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) =>
      _run(() => inner.byNumber(invoiceNumber));
}

/// Pumps the app signed in with [token] (clock 2026-12-09 10:15 UTC) and
/// opens [location]: with [push], over the invoices list so it has a back
/// button.
///
/// Seeded invoices, numbered by date like Laravel: the demo worker's 494
/// (replaced by 495), 495, 496 cancelled, 498 partial, 500 a debt past due
/// and 502 today, paid; another worker's 497, 499 and 501.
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
  final reader = ScriptedInvoiceReader(sl<SaleDraftRepo>() as FakeSalesRepo);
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
