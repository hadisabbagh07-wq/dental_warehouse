import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/units_edit/units_edit_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/unit_products.dart';

void main() {
  late FakeCatalogRepo server;
  setUp(
    () => server = FakeCatalogRepo(
      seed: [unitProduct, ...fakeCatalog.skip(1)],
      latency: Duration.zero,
    ),
  );

  Future<UnitsEditCubit> open(int id) async {
    final c = UnitsEditCubit(server, server, server, id);
    addTearDown(c.close);
    await c.load();
    return c;
  }

  UnitsEditEditing editing(UnitsEditCubit c) => c.state as UnitsEditEditing;

  test('opens with the units as they are', () async {
    final s = editing(await open(1));
    expect(s.draft.base, 1);
    expect(
      [for (final r in s.draft.extra) (r.unitId, r.factor, r.barcode)],
      [(2, '10', '6291000009016'), (8, '40', '')],
    );
    expect(s.draft.extra.first.firstPrice, isNotEmpty);
    expect(s.draft.extra.last.secondPrice, isEmpty);
    expect(s.isDirty, isFalse);
  });

  test('nothing changed: nothing is saved', () async {
    final c = await open(1);
    await c.save();
    expect(c.state, isA<UnitsEditEditing>());
  });

  test('defines a box on a product without units', () async {
    final c = await open(2);
    expect(editing(c).draft.isEmpty, isTrue);
    c.edit(editing(c).draft.withBase(1).added());
    c.edit(
      editing(c).draft.replaced(
        editing(c).draft.extra.single.copyWith(
          unitId: 2,
          factor: '10',
          firstPrice: '1000',
          barcode: 'BOX-2',
        ),
      ),
    );
    await c.save();
    final saved = (c.state as UnitsEditSaved).product;
    expect(saved.units.map((u) => u.name), ['قطعة', 'علبة']);
    expect(saved.units.last.barcode, 'BOX-2');
  });

  test('what is missing stays on its field; typing clears it', () async {
    final c = await open(2);
    c.edit(editing(c).draft.added());
    await c.save();
    expect(editing(c).fieldErrors.keys, {
      'units.0.unit_id',
      'units.1.unit_id',
      'units.1.factor',
    });
    c.edit(editing(c).draft.withBase(1), field: 'units.0.unit_id');
    expect(editing(c).fieldErrors.keys, isNot(contains('units.0.unit_id')));
  });

  test('a barcode of another product: named, nothing saved', () async {
    final c = await open(1);
    final box = editing(c).draft.extra.first;
    c.edit(
      editing(c).draft.replaced(box.copyWith(barcode: fakeCatalog[2].barcode)),
    );
    await c.save();
    expect(editing(c).fieldErrors, {
      'units.1.barcode': [ProductDraftError.barcodeTaken, fakeCatalog[2].name],
    });
    expect(editing(c).saving, isFalse);
  });

  test('a barcode may move from one unit to another', () async {
    final c = await open(1);
    final [box, carton] = editing(c).draft.extra;
    c.edit(
      editing(c).draft
          .replaced(box.copyWith(barcode: ''))
          .replaced(carton.copyWith(barcode: box.barcode)),
    );
    await c.save();
    expect((c.state as UnitsEditSaved).product.units.map((u) => u.barcode), [
      unitProduct.barcode,
      null,
      '6291000009016',
    ]);
  });

  test('another base unit with stock: the server message', () async {
    final c = await open(1);
    c.edit(editing(c).draft.withBase(5));
    await c.save();
    expect(editing(c).error?.code, ApiCodes.baseUnitLocked);
    expect(editing(c).fieldErrors, isEmpty);
  });

  test('removing the units', () async {
    final c = await open(1);
    c.edit(const UnitsDraft());
    await c.save();
    expect((c.state as UnitsEditSaved).product.units, isEmpty);
  });

  test('not found, offline, and offline while saving', () async {
    expect((await open(99999)).state, isA<UnitsEditNotFound>());
    final c = await open(1);
    c.edit(editing(c).draft.without(1));
    server.offline = true;
    await c.save();
    expect(editing(c).error?.type, ApiErrorType.network);
    expect((await open(1)).state, isA<UnitsEditFailure>());
  });
}
