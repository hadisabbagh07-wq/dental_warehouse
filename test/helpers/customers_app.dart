import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'pump_component.dart';
import 'test_app.dart';

const workerToken = 'fake-token-1';
const adminToken = 'fake-token-2';

/// The in-memory customers backend, with switches for the screen states:
/// [failure] makes every call fail with that error, and while [gate] is
/// set every call waits for it (to see the loading state).
final class ScriptedCustomersRepo implements CustomersRepo, CustomerAdminRepo {
  new(this.inner);

  final FakeCustomersRepo inner;
  ApiError? failure;
  Completer<void>? gate;

  Future<ApiResult<T>> _run<T>(Future<ApiResult<T>> Function() call) async {
    if (gate case final g?) await g.future;
    if (failure case final f?) return Failure(f);
    return await call();
  }

  @override
  Future<ApiResult<PageData<CustomerModel>>> list({
    String query = '',
    PriceTier? priceTier,
    int page = 1,
  }) => _run(() => inner.list(query: query, priceTier: priceTier, page: page));

  @override
  Future<ApiResult<CustomerModel>> get(CustomerId id) =>
      _run(() => inner.get(id));

  @override
  Future<ApiResult<CustomerModel>> create(CustomerDraft draft) =>
      _run(() => inner.create(draft));

  @override
  Future<ApiResult<CustomerModel>> update(CustomerId id, CustomerDraft draft) =>
      _run(() => inner.update(id, draft));

  @override
  Future<ApiResult<void>> delete(CustomerId id) => _run(() => inner.delete(id));
}

const serverError = ApiError(ApiErrorType.server, statusCode: 500);
const networkError = ApiError(ApiErrorType.network);

/// Pumps the whole app signed in with [token], replaces the customers
/// backend with a [ScriptedCustomersRepo] over [seed], then opens
/// [location]: with [push], on top of the customers list (so it has a
/// back button). [setup] runs before the screen loads. [workersMayEdit]
/// false plays today's Laravel (`403` on a worker's edit).
Future<ScriptedCustomersRepo> pumpCustomersApp(
  WidgetTester tester, {
  String token = workerToken,
  String location = '/customers',
  List<CustomerModel>? seed,
  bool dark = false,
  double textScale = 1,
  void Function(ScriptedCustomersRepo repo)? setup,
  bool push = false,
  bool workersMayEdit = false,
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
  final repo = ScriptedCustomersRepo(
    FakeCustomersRepo(
      permissions: () async =>
          harness.session.state.user?.permissions ?? const {},
      seed: seed ?? fakeCustomers,
      latency: Duration.zero,
      workersMayEdit: workersMayEdit,
    ),
  );
  sl
    ..registerSingleton<CustomersRepo>(repo)
    ..registerSingleton<CustomerAdminRepo>(repo);
  setup?.call(repo);
  await tester.pumpWidget(app);
  await settle(tester);
  if (push) {
    appRouter(tester).go('/customers');
    await settle(tester);
    unawaited(appRouter(tester).push<Object?>(location));
  } else {
    appRouter(tester).go(location);
  }
  await settle(tester);
  return repo;
}

GoRouter appRouter(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Navigator).first));

String appLocation(WidgetTester tester) =>
    appRouter(tester).routerDelegate.currentConfiguration.uri.toString();

/// Lets futures, the 300 ms search debounce and page transitions finish.
/// Skeletons animate forever, so never pumpAndSettle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
