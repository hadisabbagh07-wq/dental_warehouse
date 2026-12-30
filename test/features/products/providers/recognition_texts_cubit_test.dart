import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/recognition_texts/recognition_texts_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/scripted_editor.dart';

void main() {
  late FakeCatalogRepo server;
  late ProductModel product;
  setUp(() async {
    server = FakeCatalogRepo(latency: Duration.zero);
    product = (await server.setRecognitionTexts(9, [
      'Filtek',
      '7018A2',
    ])).dataOrNull!;
  });

  RecognitionTextsCubit build() => RecognitionTextsCubit(server, product);

  test('only a real change can be saved', () {
    final cubit = build();
    expect(cubit.canSave, isFalse);
    cubit.edit(['Filtek ', '', '7018A2']);
    expect(cubit.canSave, isFalse);
    cubit.edit(['Filtek']);
    expect(cubit.canSave, isTrue);
  });

  blocTest<RecognitionTextsCubit, RecognitionTextsState>(
    'saves the cleaned list',
    build: build,
    act: (c) async {
      c.edit([' Filtek  Z350 ', '', '7018A2']);
      await c.save();
    },
    skip: 1,
    expect: () => [
      isA<RecognitionTextsEditing>().having((s) => s.saving, 'saving', true),
      isA<RecognitionTextsSaved>().having(
        (s) => s.product.recognitionTexts,
        'texts',
        ['Filtek Z350', '7018A2'],
      ),
    ],
  );

  test('removing every text saves an empty list', () async {
    final cubit = build()..edit(const []);
    await cubit.save();
    expect((await server.latest(9)).dataOrNull!.recognitionTexts, isEmpty);
  });

  test('a refusal of one text is said by the fields; typing clears it, '
      'anything else keeps the error', () async {
    const refusal = ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      message: 'عام',
      fieldErrors: {
        'recognition_texts.0': ['النص طويل.'],
      },
    );
    final cubit = RecognitionTextsCubit(
      RefusingEditor(product, refusal),
      product,
    )..edit(['X1']);
    await cubit.save();
    final refused = cubit.state as RecognitionTextsEditing;
    expect(refused.fieldError, 'النص طويل.');
    expect(refused.error, isNull);
    cubit.edit(['X12']);
    expect((cubit.state as RecognitionTextsEditing).fieldError, isNull);

    server.offline = true;
    final offline = build()..edit(['X1']);
    await offline.save();
    expect(
      (offline.state as RecognitionTextsEditing).error?.type,
      ApiErrorType.network,
    );
  });
}
