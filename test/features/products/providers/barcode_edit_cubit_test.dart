import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/barcode_edit/barcode_edit_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/unit_products.dart';

final class _MockEditor extends Mock implements ProductEditor;

final class _MockWriter extends Mock implements ProductsWriter;

void main() {
  late FakeCatalogRepo server;
  setUp(
    () => server = FakeCatalogRepo(
      seed: [unitProduct, ...fakeCatalog.skip(1)],
      latency: Duration.zero,
    ),
  );

  ProductModel of(int id) =>
      id == 1 ? unitProduct : fakeCatalog.singleWhere((p) => p.id == id);
  BarcodeEditCubit cubit(int id, {ProductUnitModel? unit}) =>
      BarcodeEditCubit(server, server, of(id), unit: unit);
  final box = unitProduct.extraUnits.first;
  final carton = unitProduct.extraUnits.last;

  Matcher saved(String? barcode) => isA<BarcodeEditSaved>().having(
    (s) => s.product.barcode,
    'barcode',
    barcode,
  );
  Matcher taken(String name) => isA<BarcodeEditEditing>()
      .having((s) => s.owner, 'owner', name)
      .having((s) => s.saving, 'saving', false);
  const saving = BarcodeEditState.editing(saving: true);

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'a free barcode is saved, cleaned like a scan',
    build: () => cubit(9),
    act: (c) => c.save(' ٤٠٠٦٣٨١٣٣٣٩٣١ '),
    expect: () => [saving, saved('4006381333931')],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'a barcode of another product is named and nothing is saved',
    build: () => cubit(9),
    act: (c) => c.save('6291000000020'),
    expect: () => [saving, taken(of(2).name)],
    verify: (_) async =>
        expect((await server.latest(9)).dataOrNull!.barcode, isNull),
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    "a barcode of another product's unit names the unit too",
    build: () => cubit(9),
    act: (c) => c.save(box.barcode!),
    expect: () => [saving, taken('${unitProduct.name} (علبة)')],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'another unit of the same product counts as taken',
    build: () => cubit(1, unit: carton),
    act: (c) => c.save(box.barcode!),
    expect: () => [saving, taken('${unitProduct.name} (علبة)')],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    "the piece's barcode is taken for the carton",
    build: () => cubit(1, unit: carton),
    act: (c) => c.save(unitProduct.barcode!),
    expect: () => [saving, taken('${unitProduct.name} (قطعة)')],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'a free barcode goes to the unit, not to the product',
    build: () => cubit(1, unit: carton),
    act: (c) => c.save('CARTON-1'),
    expect: () => [saving, saved(unitProduct.barcode)],
    verify: (c) => expect(
      (c.state as BarcodeEditSaved).product.extraUnits.last.barcode,
      'CARTON-1',
    ),
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'delete sends null, with no lookup',
    build: () => cubit(2),
    act: (c) => c.delete(),
    expect: () => [saving, saved(null)],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'blank or unchanged sends nothing',
    build: () => cubit(2),
    act: (c) async {
      expect(c.canSave('  '), isFalse);
      expect(c.canSave(of(2).barcode!), isFalse);
      expect(c.canSave('NEW'), isTrue);
      await c.save('');
      await c.save(of(2).barcode!);
    },
    expect: () => <BarcodeEditState>[],
  );

  blocTest<BarcodeEditCubit, BarcodeEditState>(
    'offline: the error, nothing saved; typing clears it',
    build: () {
      server.offline = true;
      return cubit(9);
    },
    act: (c) async {
      await c.save('NEW');
      c.edited();
    },
    expect: () => [
      saving,
      const BarcodeEditState.editing(error: ApiError(ApiErrorType.network)),
      const BarcodeEditState.editing(),
    ],
  );

  group('a refusal of the save', () {
    late _MockEditor editor;
    late _MockWriter writer;
    BarcodeEditCubit refused(ApiError error) {
      editor = _MockEditor();
      writer = _MockWriter();
      when(() => writer.barcodeOwner(any()))
          .thenAnswer((_) async => const Success(null));
      when(() => editor.setBarcode(any(), any(), unitId: any(named: 'unitId')))
          .thenAnswer((_) async => Failure(error));
      return BarcodeEditCubit(writer, editor, of(9));
    }

    blocTest<BarcodeEditCubit, BarcodeEditState>(
      'of the barcode itself lands under the field',
      build: () => refused(
        const ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          message: 'عام',
          fieldErrors: {
            'units.2.barcode': ['الباركود مستخدم من قبل.'],
          },
        ),
      ),
      act: (c) => c.save('NEW'),
      expect: () => [
        saving,
        const BarcodeEditState.editing(fieldError: 'الباركود مستخدم من قبل.'),
      ],
    );

    const conflict = ApiError(
      ApiErrorType.conflict,
      statusCode: 409,
      message: 'تغيّر المنتج.',
    );
    blocTest<BarcodeEditCubit, BarcodeEditState>(
      'of anything else keeps the server error; it is sent once',
      build: () => refused(conflict),
      act: (c) => c.save('NEW'),
      expect: () => [saving, const BarcodeEditState.editing(error: conflict)],
      verify: (_) => verify(() => editor.setBarcode(9, 'NEW')).called(1),
    );
  });
}
