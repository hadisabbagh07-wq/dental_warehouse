import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/catalog_app.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/missing_prices.dart';
import '../../../helpers/unit_products.dart';
import '../../invoices/repo/sales_contract_test.dart' show worker;

const _p1 = '6291000000013';
const _p3 = '6291000000037';
const _unknown = '4006381333931';

class _MockSaleRepo extends Mock implements SaleDraftRepo;

void main() {
  setUpAll(() => registerFallbackValue(const OpenDraftRequest()));

  late ScriptedCatalogRepo reader;
  late FakeSalesRepo server;
  late SaleDraftCubit sale;
  late DateTime now;

  /// The open sale over [repo] (default: the fake server).
  Future<void> openSale({SaleDraftRepo? repo}) async {
    sale = SaleDraftCubit(
      repo ?? server,
      SaleDraftIdStore(FakeCachingServices()),
      userId: worker.id.value,
    );
    addTearDown(sale.close);
    await sale.open();
  }

  setUp(() async {
    final catalog = [...fakeCatalog, firstMissing];
    reader = ScriptedCatalogRepo(
      FakeCatalogRepo(seed: catalog, latency: Duration.zero),
    );
    server = FakeSalesRepo(
      user: () => worker,
      catalog: catalog,
      latency: Duration.zero,
    );
    now = DateTime.utc(2026, 12, 10, 9);
    await openSale();
  });

  BarcodeScanCubit scanner([
    ScanRequestModel request = const ScanRequestModel.sale(),
  ]) => BarcodeScanCubit(reader, sale, request, clock: () => now);

  InvoiceModel invoice() => (sale.state as SaleDraftReady).invoice;
  Map<int, int> onSale() => {
    for (final i in invoice().items) i.productId: i.quantity,
  };

  TypeMatcher<BarcodeScanScanning> scanning({
    bool busy = false,
    int added = 0,
  }) => isA<BarcodeScanScanning>()
      .having((s) => s.busy, 'busy', busy)
      .having((s) => s.added, 'added', added);

  group('sale', () {
    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'busy while the server looks, then on the invoice',
      build: scanner,
      act: (c) => c.onCode(_p1),
      expect: () => [
        scanning(busy: true),
        scanning(added: 1).having(
          (s) => s.notice,
          'notice',
          isA<ScanNoticeAdded>()
              .having((n) => n.name, 'name', invoice().items.single.productName)
              .having((n) => n.onInvoice, 'onInvoice', 1),
        ),
      ],
      verify: (_) => expect(onSale(), {1: 1}),
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'the same text inside 1.5 s is one read; after it, another',
      build: scanner,
      act: (c) async {
        await c.onCode(_p1);
        now = now.add(const Duration(milliseconds: 500));
        await c.onCode(' $_p1 ');
        now = now.add(const Duration(seconds: 2));
        await c.onCode(_p1);
      },
      skip: 3,
      expect: () => [scanning(added: 2)],
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'typed codes skip the repeat filter',
      build: scanner,
      act: (c) async {
        await c.onCode(_p1, typed: true);
        await c.onCode(_p1, typed: true);
      },
      skip: 3,
      expect: () => [scanning(added: 2)],
    );

    test('undo takes off only what the last scan added', () async {
      await sale.addProduct(1, quantity: 4);
      final c = scanner();
      await c.onCode(_p1);
      await c.onCode(_p3);
      await c.undo();
      expect(onSale(), {1: 5});
      expect((c.state as BarcodeScanScanning).added, 1);
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeUndone>());
      // Only once.
      await c.undo();
      expect(onSale(), {1: 5});
      now = now.add(const Duration(seconds: 5));
      await c.onCode(_p1);
      await c.undo();
      expect(onSale(), {1: 5});
      await c.close();
    });

    test('undo refused: says why, the scan stays', () async {
      final c = scanner();
      await c.onCode(_p1);
      server.offline = true;
      await c.undo();
      expect(
        (c.state as BarcodeScanScanning).notice,
        const ScanNotice.refused(ApiError(ApiErrorType.network)),
      );
      await c.close();
    });

    test('no stock left: the server refuses, and only the scanner says '
        'it', () async {
      final stock = server.stockOf(3);
      await sale.addProduct(3, quantity: stock);
      final c = scanner();
      await c.onCode(_p3);
      expect(
        (c.state as BarcodeScanScanning).notice,
        isA<ScanNoticeRefused>().having(
          (n) => n.error.code,
          'code',
          ApiCodes.insufficientStock,
        ),
      );
      expect((c.state as BarcodeScanScanning).busy, isFalse);
      expect(onSale(), {3: stock});
      expect((sale.state as SaleDraftReady).error, isNull);
      await c.close();
    });

    test(
      'a product code, which the scan does not know, is added too',
      () async {
        final c = scanner();
        await c.onCode('CMP-109');
        expect(onSale(), {9: 1});
        await c.close();
      },
    );

    test('no first price: added on the second', () async {
      final c = scanner();
      await c.onCode(firstMissing.barcode!);
      final line = invoice().items.single;
      expect(line.productId, firstMissing.id);
      expect(line.priceTier, PriceTier.second);
      await c.close();
    });

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'unknown stays busy until the sheet closes; resume clears it',
      build: scanner,
      act: (c) async {
        await c.onCode(_unknown);
        await c.onCode(_p3); // ignored: the sheet is open
        c.resume();
      },
      expect: () => [
        scanning(busy: true),
        scanning(busy: true).having(
          (s) => s.notice,
          'notice',
          ScanNotice.unknown(code: ProductCode.parse(_unknown)),
        ),
        scanning().having((s) => s.notice, 'notice', isNull),
      ],
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'a misread is said at once, and nothing is sent',
      build: scanner,
      act: (c) => c.onCode('6291000000014'),
      expect: () => [
        scanning().having(
          (s) => s.notice,
          'notice',
          const ScanNotice.misread(),
        ),
      ],
    );

    test('offline: failed; retry adds once back', () async {
      final c = scanner();
      server.offline = true;
      await c.onCode(_p1);
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeFailed>());
      // Still offline: nothing is sent.
      await c.retry();
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeFailed>());
      server.offline = false;
      await c.retry();
      expect(onSale(), {1: 1});
      expect((sale.state as SaleDraftReady).offline, isFalse);
      await c.close();
    });

    for (final type in [ApiErrorType.timeout, ApiErrorType.server]) {
      test('the answer was lost (${type.name}) but the scan arrived: retry '
          'does not add it twice', () async {
        final repo = _MockSaleRepo();
        when(() => repo.openDraft(any()))
            .thenAnswer((_) async => const Success(null));
        when(() => repo.open(any())).thenAnswer(
          (i) => server.open(i.positionalArguments.single as OpenDraftRequest),
        );
        when(
          () => repo.draft(any()),
        ).thenAnswer((i) => server.draft(i.positionalArguments.single as int));
        var lose = true;
        when(() => repo.scan(any(), any())).thenAnswer((i) async {
          final [id as int, code as String] = i.positionalArguments;
          final answer = await server.scan(id, code);
          return lose ? Failure(ApiError(type)) : answer;
        });
        await openSale(repo: repo);
        final c = scanner();
        await c.onCode(_p1);
        lose = false;
        await c.retry();
        expect(onSale(), {1: 1});
        expect(
          (c.state as BarcodeScanScanning).notice,
          isA<ScanNoticeAdded>().having((n) => n.onInvoice, 'onInvoice', 1),
        );
        verify(() => repo.scan(any(), any())).called(1);
        // The next code is sent as usual.
        await c.onCode(_p3);
        expect(onSale(), {1: 1, 3: 1});
        await c.close();
      });
    }

    test('not sure: nothing added until the seller picks', () async {
      server.unsureBarcodes[_unknown] = [1, 3, 9999];
      final c = scanner();
      await c.onCode(_unknown);
      final s = c.state as BarcodeScanScanning;
      expect(s.busy, isTrue);
      final notice = s.notice! as ScanNoticeChoose;
      expect([for (final p in notice.candidates) p.id], [1, 3]);
      expect(onSale(), isEmpty);
      await c.choose(notice.candidates.last);
      expect(onSale(), {3: 1});
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeAdded>());
      await c.undo();
      expect(onSale(), isEmpty);
      await c.close();
    });

    test('not sure, with nothing to choose from: search by name', () async {
      server.unsureBarcodes[_unknown] = [];
      final c = scanner();
      await c.onCode(_unknown);
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeUnknown>());
      await c.close();
    });

    test('the pick was handled before: the sale is read again', () async {
      server.unsureBarcodes[_unknown] = [1, 3];
      final c = scanner();
      await c.onCode(_unknown);
      final notice =
          (c.state as BarcodeScanScanning).notice! as ScanNoticeChoose;
      await server.confirmScan(
        invoice().id,
        notice.scanId!,
        const ConfirmScanRequest(productId: 1, priceTier: PriceTier.first),
      );
      await c.choose(notice.candidates.first);
      expect(onSale(), {1: 1});
      expect((sale.state as SaleDraftReady).error, isNull);
      await c.close();
    });

    test('a pick without a scan id is added as a tapped product', () async {
      final repo = _MockSaleRepo();
      when(() => repo.openDraft(any()))
          .thenAnswer((_) async => const Success(null));
      when(() => repo.open(any())).thenAnswer(
        (i) => server.open(i.positionalArguments.single as OpenDraftRequest),
      );
      when(() => repo.scan(any(), any())).thenAnswer(
        (_) async => Success(
          SaleScanModel(
            result: SaleScanResult.needsConfirmation,
            candidates: const [SaleScanCandidateModel(3)],
            invoice: invoice(),
          ),
        ),
      );
      registerFallbackValue(const AddItemRequest.product(1, quantity: 1));
      when(() => repo.addItem(any(), any())).thenAnswer(
        (i) => server.addItem(
          i.positionalArguments.first as int,
          i.positionalArguments.last as AddItemRequest,
        ),
      );
      await openSale(repo: repo);
      final c = scanner();
      await c.onCode(_unknown);
      final notice =
          (c.state as BarcodeScanScanning).notice! as ScanNoticeChoose;
      await c.choose(notice.candidates.single);
      expect(onSale(), {3: 1});
      await c.close();
    });

    test('the sale expired meanwhile: the scanner closes', () async {
      final c = scanner();
      await server.cancel(invoice().id);
      await c.onCode(_p1);
      expect(c.state, isA<BarcodeScanDone>());
      expect(sale.state, const SaleDraftState.expired());
      await c.close();
    });

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'search by name closes; what was scanned stays on the sale',
      build: scanner,
      act: (c) async {
        await c.onCode(_p1);
        c.searchByName(photoLines: ['Filtek']);
      },
      skip: 2,
      expect: () => [
        isA<BarcodeScanDone>()
            .having((s) => s.outcome.searchByName, 'searchByName', isTrue)
            .having((s) => s.outcome.photoLines, 'lines', ['Filtek']),
      ],
      verify: (_) => expect(onSale(), {1: 1}),
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'after done, codes, retry, undo and resume do nothing',
      build: scanner,
      act: (c) async {
        c.finish();
        await c.onCode(_p1);
        await c.retry();
        await c.undo();
        c
          ..resume()
          ..finish();
      },
      expect: () => [
        isA<BarcodeScanDone>().having(
          (s) => s.outcome.isEmpty,
          'empty',
          isTrue,
        ),
      ],
    );
  });

  group('a product confirmed on the photo screen', () {
    final p9 = fakeCatalog.firstWhere((p) => p.id == 9);

    test('sale: added, twice is two, up to the stock', () async {
      final c = scanner();
      await c.onPicked(p9);
      await c.onPicked(p9);
      expect(onSale(), {9: 2});
      await sale.addProduct(9, quantity: server.stockOf(9));
      await c.onPicked(p9);
      expect((c.state as BarcodeScanScanning).notice, isA<ScanNoticeRefused>());
      await c.close();
    });

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'catalog: closes with it to open',
      build: () => scanner(const ScanRequestModel.catalog()),
      act: (c) async {
        await c.onPicked(p9);
        await c.onPicked(p9);
      },
      expect: () => [
        isA<BarcodeScanDone>().having((s) => s.outcome.open?.id, 'open', 9),
      ],
    );
  });

  for (final request in const [
    ScanRequestModel.catalog(),
    ScanRequestModel.returns(),
  ]) {
    blocTest<BarcodeScanCubit, BarcodeScanState>(
      '${request.purpose.name}: the first known code finishes with the '
      'product; the sale is not touched',
      build: () => scanner(request),
      act: (c) => c.onCode('CMP-109'),
      expect: () => [
        scanning(busy: true),
        isA<BarcodeScanDone>().having((s) => s.outcome.open?.id, 'open', 9),
      ],
      verify: (_) => expect(onSale(), isEmpty),
    );
  }

  group('units', () {
    setUp(() async {
      reader = ScriptedCatalogRepo(
        FakeCatalogRepo(seed: [unitProduct], latency: Duration.zero),
      );
      server = FakeSalesRepo(
        user: () => worker,
        catalog: [unitProduct],
        latency: Duration.zero,
      );
      await openSale();
    });
    List<(String?, int)> lines() => [
      for (final i in invoice().items) (i.unitName, i.quantity),
    ];

    test('the barcode of the box adds a box; undo takes that one', () async {
      final c = scanner();
      addTearDown(c.close);
      await c.onCode(unitProduct.barcode!);
      now = now.add(const Duration(seconds: 3));
      await c.onCode('6291000009016');
      expect(lines(), [('قطعة', 1), ('علبة', 1)]);
      final notice = (c.state as BarcodeScanScanning).notice;
      expect((notice! as ScanNoticeAdded).unit, 'علبة');
      await c.undo();
      expect(lines(), [('قطعة', 1)]);
    });

    test('a product code asks for the unit first', () async {
      final c = scanner();
      addTearDown(c.close);
      await c.onCode(unitProduct.productCode);
      final asked = c.state as BarcodeScanScanning;
      expect(asked.busy, isTrue);
      expect(asked.notice, isA<ScanNoticeChooseUnit>());
      expect(lines(), isEmpty);
      await c.chooseUnit(unitProduct.unit(2)!);
      expect(lines(), [('علبة', 1)]);
      expect((c.state as BarcodeScanScanning).busy, isFalse);
    });

    test('closing the choice adds nothing', () async {
      final c = scanner();
      addTearDown(c.close);
      await c.onCode(unitProduct.productCode);
      c.resume();
      expect((c.state as BarcodeScanScanning).busy, isFalse);
      await c.chooseUnit(unitProduct.unit(2)!);
      expect(lines(), isEmpty);
    });
  });

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'catalog, offline: failed with retry; retry opens once back',
    build: () => scanner(const ScanRequestModel.catalog()),
    act: (c) async {
      reader.failure = const ApiError(ApiErrorType.network);
      await c.onCode(_p1);
      reader.failure = null;
      await c.retry();
    },
    expect: () => [
      scanning(busy: true),
      scanning().having((s) => s.notice, 'notice', isA<ScanNoticeFailed>()),
      scanning(busy: true),
      isA<BarcodeScanDone>(),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'barcode field: a misread waits, a good code closes, nothing looked up',
    build: () {
      reader.failure = const ApiError(ApiErrorType.server);
      return scanner(const ScanRequestModel.barcode());
    },
    act: (c) async {
      await c.onCode('6291000000014');
      await c.onCode(' $_p1 ');
    },
    expect: () => [
      scanning().having((s) => s.notice, 'notice', isA<ScanNoticeMisread>()),
      isA<BarcodeScanDone>().having((s) => s.outcome.code, 'code', _p1),
    ],
  );
}
