import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/open_drafts/open_drafts_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_caching_services.dart';
import '../repo/sales_contract_test.dart' show admin, worker;

class _MockReader extends Mock implements InvoiceReader;

void main() {
  setUpAll(() => registerFallbackValue(const InvoicesQueryRequest()));

  const offline = ApiError(ApiErrorType.network);
  late AppUserModel user;
  late DateTime now;
  late FakeSalesRepo server;
  late SaleDraftCubit sale;

  setUp(() {
    user = worker;
    now = DateTime.utc(2026, 12, 9, 10);
    server = FakeSalesRepo(
      user: () => user,
      now: () => now,
      latency: Duration.zero,
    );
    sale = SaleDraftCubit(
      server,
      SaleDraftIdStore(FakeCachingServices()),
      userId: worker.id.value,
    );
    addTearDown(sale.close);
  });

  OpenDraftsCubit build() =>
      OpenDraftsCubit(server, sale, sellerId: user.id.value);

  Future<InvoiceModel> draft() async =>
      (await server.open(const OpenDraftRequest())).dataOrNull!;

  List<int> ids(OpenDraftsCubit c) => [
    for (final d in (c.state as OpenDraftsSuccess).drafts) d.id,
  ];

  test('asks for the drafts of this seller', () async {
    final reader = _MockReader();
    when(() => reader.invoices(any())).thenAnswer(
      (_) async => const Success(
        PageData(
          items: [],
          pagination: Pagination(
            currentPage: 1,
            lastPage: 1,
            perPage: 100,
            total: 0,
          ),
        ),
      ),
    );
    final c = OpenDraftsCubit(reader, sale, sellerId: 7);
    addTearDown(c.close);
    await c.load();
    final query =
        verify(() => reader.invoices(captureAny())).captured.single
            as InvoicesQueryRequest;
    expect(query.toJson(), {
      'status': 'draft',
      'seller_id': 7,
      'page': 1,
      'per_page': 100,
    });
  });

  blocTest<OpenDraftsCubit, OpenDraftsState>(
    'load: loading, then empty',
    build: build,
    act: (c) => c.load(),
    expect: () => const [OpenDraftsState.loading(), OpenDraftsState.empty()],
  );

  blocTest<OpenDraftsCubit, OpenDraftsState>(
    'load offline: failure; retry loads',
    setUp: () => server.offline = true,
    build: build,
    act: (c) async {
      await c.load();
      server.offline = false;
      await c.load();
    },
    expect: () => const [
      OpenDraftsState.loading(),
      OpenDraftsState.failure(error: offline),
      OpenDraftsState.loading(),
      OpenDraftsState.empty(),
    ],
  );

  test('newest first; an expired draft is not listed', () async {
    await draft();
    now = now.add(const Duration(minutes: 60));
    final second = await draft();
    now = now.add(const Duration(minutes: 1));
    final third = await draft();
    now = now.add(const Duration(minutes: 59));
    final c = build();
    addTearDown(c.close);
    await c.load();
    expect(ids(c), [third.id, second.id]);
  });

  test("an admin sees only their own, not a worker's", () async {
    await draft();
    user = admin;
    final own = await draft();
    final c = build();
    addTearDown(c.close);
    await c.load();
    expect(ids(c), [own.id]);
  });

  test('a failed refresh keeps the rows and says why', () async {
    final d = await draft();
    final c = build();
    addTearDown(c.close);
    await c.load();
    server.offline = true;
    await c.refresh();
    expect(ids(c), [d.id]);
    expect((c.state as OpenDraftsSuccess).staleError, offline);
    server.offline = false;
    await c.refresh();
    expect((c.state as OpenDraftsSuccess).staleError, isNull);
  });

  test('open: the row waits, then it is the current sale', () async {
    final d = await draft();
    final c = build();
    addTearDown(c.close);
    await c.load();
    final opening = <int?>[];
    final sub = c.stream.listen(
      (s) => opening.add((s as OpenDraftsSuccess).openingId),
    );
    final first = c.open(d.id);
    // A second tap while it opens does nothing.
    expect(await c.open(d.id), isNull);
    expect(await first, isNull);
    await pumpEventQueue();
    await sub.cancel();
    expect(opening, [d.id, null]);
    expect((sale.state as SaleDraftReady).invoice.id, d.id);
  });

  test('open: a draft that expired meanwhile leaves the list', () async {
    final old = await draft();
    now = now.add(const Duration(minutes: 90));
    final young = await draft();
    final c = build();
    addTearDown(c.close);
    await c.load();
    now = now.add(const Duration(minutes: 31));
    expect((await c.open(old.id))?.code, ApiCodes.draftNotFound);
    expect(ids(c), [young.id]);
    expect((c.state as OpenDraftsSuccess).openingId, isNull);
    expect(sale.state, const SaleDraftState.none());
  });

  test('open offline: the rows stay and can be tapped again', () async {
    final d = await draft();
    final c = build();
    addTearDown(c.close);
    await c.load();
    server.offline = true;
    expect(await c.open(d.id), offline);
    expect(ids(c), [d.id]);
    expect((c.state as OpenDraftsSuccess).openingId, isNull);
  });
}
