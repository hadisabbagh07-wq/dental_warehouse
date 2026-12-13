import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/scripted_products_repo.dart';

const _p1 = '6291000000013';
const _p3 = '6291000000037';

void main() {
  late ScriptedProductsRepo reader;
  late DateTime now;

  setUp(() {
    final perms = defaultPermissionsFor(Role.worker);
    reader = ScriptedProductsRepo(
      FakeProductsRepo(permissions: () async => perms, latency: Duration.zero),
    );
    now = DateTime.utc(2026, 12, 10, 9);
  });

  BarcodeScanCubit sale({Map<ProductId, int> inCart = const {}}) =>
      BarcodeScanCubit(
        reader,
        ScanRequestModel.sale(inCart: inCart),
        clock: () => now,
      );

  TypeMatcher<BarcodeScanScanning> scanning({
    bool busy = false,
    List<int>? quantities,
  }) {
    var m = isA<BarcodeScanScanning>().having((s) => s.busy, 'busy', busy);
    if (quantities != null) {
      m = m.having(
        (s) => [for (final l in s.lines) l.quantity],
        'quantities',
        quantities,
      );
    }
    return m;
  }

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'sale: busy while looking up, then added',
    build: sale,
    act: (c) => c.onCode(_p1),
    expect: () => [
      scanning(busy: true),
      scanning(quantities: [1]).having(
        (s) => s.notice,
        'notice',
        isA<ScanNoticeAdded>().having((n) => n.count, 'count', 1),
      ),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'the same text inside 1.5 s is one read; after it, another',
    build: sale,
    act: (c) async {
      await c.onCode(_p1);
      now = now.add(const Duration(milliseconds: 500));
      await c.onCode(' $_p1 ');
      now = now.add(const Duration(seconds: 2));
      await c.onCode(_p1);
    },
    skip: 3,
    expect: () => [
      scanning(quantities: [2]),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'typed codes skip the repeat filter',
    build: sale,
    act: (c) async {
      await c.onCode(_p1, typed: true);
      await c.onCode(_p1, typed: true);
    },
    skip: 3,
    expect: () => [
      scanning(quantities: [2]),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'stock already on the sale counts against the scan',
    build: () {
      final stock = reader.inner.peek(const ProductId(1))!.stockQuantity;
      return sale(inCart: {const ProductId(1): stock});
    },
    act: (c) => c.onCode(_p1),
    expect: () => [
      scanning(busy: true),
      scanning(quantities: [])
          .having((s) => s.notice, 'notice', isA<ScanNoticeStockLimit>()),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'a misread is said at once, with no lookup',
    build: sale,
    act: (c) => c.onCode('6291000000014'),
    expect: () => [
      scanning().having((s) => s.notice, 'notice', const ScanNotice.misread()),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'unknown stays busy until the sheet closes; resume clears it',
    build: sale,
    act: (c) async {
      await c.onCode('4006381333931');
      await c.onCode(_p3); // ignored: the sheet is open
      c.resume();
    },
    expect: () => [
      scanning(busy: true),
      scanning(busy: true).having(
        (s) => s.notice,
        'notice',
        ScanNotice.unknown(code: ProductCode.parse('4006381333931')),
      ),
      scanning().having((s) => s.notice, 'notice', isNull),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'offline: failed with retry; retry adds once back',
    build: sale,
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
      scanning(quantities: [1]),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'catalog: the first known code finishes with the product',
    build: () => BarcodeScanCubit(reader, const ScanRequestModel.catalog()),
    act: (c) => c.onCode('DW-000009'),
    expect: () => [
      scanning(busy: true),
      isA<BarcodeScanDone>().having(
        (s) => s.outcome.open?.id,
        'open',
        const ProductId(9),
      ),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'finish and searchByName return the scanned lines',
    build: sale,
    act: (c) async {
      await c.onCode(_p1);
      c.searchByName();
    },
    skip: 2,
    expect: () => [
      isA<BarcodeScanDone>()
          .having((s) => s.outcome.searchByName, 'searchByName', isTrue)
          .having((s) => s.outcome.added.single.quantity, 'quantity', 1),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'nothing scanned: finish is an empty outcome',
    build: sale,
    act: (c) => c.finish(),
    expect: () => [
      isA<BarcodeScanDone>().having((s) => s.outcome.isEmpty, 'empty', isTrue),
    ],
  );

  blocTest<BarcodeScanCubit, BarcodeScanState>(
    'after done, codes, retry and resume do nothing',
    build: sale,
    act: (c) async {
      c.finish();
      await c.onCode(_p1);
      await c.retry();
      c
        ..resume()
        ..finish();
    },
    expect: () => [isA<BarcodeScanDone>()],
  );

  group('a product confirmed on the photo screen', () {
    final p9 = fakeProducts.firstWhere((p) => p.id.value == 9);

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'sale: added like a scanned code, twice is two',
      build: sale,
      act: (c) => c
        ..onPicked(p9)
        ..onPicked(p9),
      expect: () => [
        scanning(quantities: [1]),
        scanning(quantities: [2]).having(
          (s) => s.notice,
          'notice',
          isA<ScanNoticeAdded>().having((n) => n.product.id.value, 'id', 9),
        ),
      ],
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'sale: stops at the stock',
      build: () => sale(inCart: {p9.id: p9.stockQuantity}),
      act: (c) => c.onPicked(p9),
      expect: () => [
        scanning().having(
          (s) => s.notice,
          'notice',
          isA<ScanNoticeStockLimit>(),
        ),
      ],
    );

    blocTest<BarcodeScanCubit, BarcodeScanState>(
      'catalog: closes with it to open',
      build: () => BarcodeScanCubit(reader, const ScanRequestModel.catalog()),
      act: (c) => c
        ..onPicked(p9)
        ..onPicked(p9),
      expect: () => [
        isA<BarcodeScanDone>().having(
          (s) => s.outcome.open?.id.value,
          'open',
          9,
        ),
      ],
    );
  });
}
