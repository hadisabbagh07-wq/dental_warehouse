import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/stock_count/stock_count_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/unit_products.dart';

final class _MockEditor extends Mock implements ProductEditor;

void main() {
  final product = fakeCatalog.first; // 40 in stock
  late FakeCatalogRepo server;
  setUp(() => server = FakeCatalogRepo(latency: Duration.zero));

  StockCountCubit cubit() => StockCountCubit(server, product);
  StockCountEditing editing(StockCountCubit c) => c.state as StockCountEditing;

  /// A cubit filled in and ready to save.
  StockCountCubit filled(String counted, {ProductEditor? editor}) =>
      StockCountCubit(editor ?? server, product)
        ..setCounted(counted)
        ..setReason(StockReason.count);

  test('the difference follows the typing; 0, blank and bad text cannot be '
      'saved', () async {
    final c = cubit();
    addTearDown(c.close);
    expect((editing(c).difference, editing(c).canSave), (null, false));
    for (final (text, difference, canSave) in [
      ('45', 5, true),
      ('37', -3, true),
      ('٤٠', 0, false),
      ('0', -40, true),
      ('-1', null, false),
      ('4x', null, false),
      ('', null, false),
    ]) {
      c.setCounted(text);
      expect(
        (editing(c).difference, editing(c).canSave),
        (difference, canSave),
        reason: text,
      );
    }
    c.setCounted('-1');
    expect(editing(c).countError, StockCountError.negative);
    await c.save();
    expect(server.stockMovements, isEmpty);
  });

  test('starts with the breakdown of a product with units', () async {
    final c = StockCountCubit(server, unitProduct);
    addTearDown(c.close);
    expect(editing(c).current, 43);
    expect(editing(c).breakdown, unitProduct.stockBreakdown);
  });

  blocTest<StockCountCubit, StockCountState>(
    'saves the difference with the reason as the note',
    build: () => filled('45'),
    act: (c) => c.save(),
    expect: () => [
      isA<StockCountEditing>().having((s) => s.saving, 'saving', true),
      const StockCountState.saved(45),
    ],
    verify: (_) => expect(server.stockMovements, [
      (productId: 1, quantity: 5, note: 'جرد'),
    ]),
  );

  blocTest<StockCountCubit, StockCountState>(
    'no reason, then "أخرى" with no text: asks, sends nothing',
    build: cubit,
    act: (c) async {
      c.setCounted('37');
      await c.save();
      expect(editing(c).reasonMissing, isTrue);
      c.setReason(StockReason.other);
      expect(editing(c).reasonMissing, isFalse);
      await c.save();
      expect(editing(c).reasonMissing, isTrue);
      expect(server.stockMovements, isEmpty);
      c.setOther('هدية لزبون');
      await c.save();
    },
    verify: (c) {
      expect(c.state, const StockCountState.saved(37));
      expect(server.stockMovements.single.note, 'هدية لزبون');
    },
  );

  test('stock changed meanwhile: shows the new number, sends nothing until '
      'confirmed again', () async {
    final c = filled('45');
    addTearDown(c.close);
    // Two were sold after the sheet opened.
    await server.adjustStock(1, difference: -2, note: 'بيع');
    server.stockMovements.clear();
    await c.save();
    expect(server.stockMovements, isEmpty);
    expect(editing(c).current, 38);
    expect(editing(c).changed, isTrue);
    expect(editing(c).saving, isFalse);
    expect(editing(c).difference, 7);
    await c.save();
    expect(c.state, const StockCountState.saved(45));
    expect(server.stockMovements.single.quantity, 7);
  });

  test(
    'stock changed to exactly the counted number: nothing left to save',
    () async {
      final c = filled('45');
      addTearDown(c.close);
      await server.adjustStock(1, difference: 5, note: 'شراء');
      server.stockMovements.clear();
      await c.save();
      expect((editing(c).difference, editing(c).canSave), (0, false));
      await c.save();
      expect(server.stockMovements, isEmpty);
    },
  );

  blocTest<StockCountCubit, StockCountState>(
    'offline: the error, what was typed stays, nothing sent',
    build: () {
      server.offline = true;
      return filled('45');
    },
    act: (c) => c.save(),
    skip: 1,
    expect: () => [
      isA<StockCountEditing>()
          .having((s) => s.error?.type, 'error', ApiErrorType.network)
          .having((s) => s.counted, 'counted', '45')
          .having((s) => s.saving, 'saving', false),
    ],
  );

  group('a server error on the save', () {
    late _MockEditor editor;
    const conflict = ApiError(
      ApiErrorType.conflict,
      statusCode: 409,
      message: 'تغيّر المخزون.',
    );
    setUp(() {
      editor = _MockEditor();
      when(() => editor.latest(any()))
          .thenAnswer((_) async => Success<ProductModel>(product));
      when(
        () => editor.adjustStock(
          any(),
          difference: any(named: 'difference'),
          note: any(named: 'note'),
        ),
      ).thenAnswer((_) async => const Failure(conflict));
    });

    blocTest<StockCountCubit, StockCountState>(
      'is shown and never sent again by itself',
      build: () => filled('45', editor: editor),
      act: (c) => c.save(),
      skip: 1,
      expect: () => [
        isA<StockCountEditing>().having((s) => s.error, 'error', conflict),
      ],
      verify: (_) =>
          verify(() => editor.adjustStock(1, difference: 5, note: 'جرد'))
              .called(1),
    );
  });
}
