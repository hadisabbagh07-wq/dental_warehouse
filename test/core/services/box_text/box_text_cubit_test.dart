import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/box_text/box_text_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

const _lines = ['3M ESPE', 'Filtek Z350', 'REF 7018A2'];

void main() {
  late FakeCatalogRepo server;
  setUp(() => server = FakeCatalogRepo(latency: Duration.zero));

  BoxTextCubit build() => BoxTextCubit(server, 9, _lines);
  Future<List<String>> saved([int id = 9]) async =>
      (await server.latest(id)).dataOrNull!.recognitionTexts;
  BoxTextEditing editing(BoxTextCubit c) => c.state as BoxTextEditing;
  Matcher isSaved(List<String> texts) => isA<BoxTextSaved>().having(
    (s) => s.product.recognitionTexts,
    'texts',
    texts,
  );

  test('every line starts unticked, and nothing can be saved', () async {
    final cubit = build();
    expect(editing(cubit).lines.map((l) => l.text), _lines);
    expect(editing(cubit).lines.any((l) => l.chosen), isFalse);
    expect(editing(cubit).canSave, isFalse);
    await cubit.save();
    expect(cubit.state, isA<BoxTextEditing>());
    expect(await saved(), isEmpty);
  });

  test('ticked lines are added after what the product has on the server '
      'now', () async {
    final cubit = build()
      ..toggle(1)
      ..toggle(2)
      ..edit(2, ' 7018A2 ');
    // Added in the dashboard while the sheet was open.
    await server.setRecognitionTexts(9, ['Dashboard']);
    await cubit.save();
    expect(cubit.state, isSaved(['Dashboard', 'Filtek Z350', '7018A2']));
    expect(await saved(), ['Dashboard', 'Filtek Z350', '7018A2']);
  });

  test('editing a line ticks it; emptied it cannot be saved', () {
    final cubit = build()..edit(0, '3M');
    expect(editing(cubit).lines.first, (text: '3M', chosen: true));
    expect(editing(cubit).canSave, isTrue);
    cubit.edit(0, '  ');
    expect(editing(cubit).canSave, isFalse);
  });

  test('a text the product already has sends nothing', () async {
    await server.setRecognitionTexts(9, ['FILTEK Z350']);
    final cubit = build()..toggle(1);
    await cubit.save();
    expect(cubit.state, isSaved(['FILTEK Z350']));
  });

  test('at most five lines can be ticked', () {
    final cubit = BoxTextCubit(server, 9, [
      for (var i = 0; i < 7; i++) 'LINE $i',
    ]);
    for (var i = 0; i < 7; i++) {
      cubit.toggle(i);
    }
    expect(editing(cubit).chosen, hasLength(5));
    expect(editing(cubit).canTickMore, isFalse);
    cubit.edit(6, 'LINE 66');
    expect(editing(cubit).chosen, hasLength(5));
    cubit.toggle(0);
    expect(editing(cubit).canTickMore, isTrue);
  });

  group('the product already has five', () {
    const five = ['A-1', 'B-2', 'C-3', 'D-4', 'E-5'];
    setUp(() => server.setRecognitionTexts(9, five));

    test('asks which to remove, and saves nothing until enough are', () async {
      final cubit = build()
        ..toggle(0)
        ..toggle(1);
      await cubit.save();
      expect(editing(cubit).full, isTrue);
      expect(editing(cubit).current, five);
      expect(editing(cubit).toRemove, 2);
      expect(await saved(), five);

      cubit.toggleRemoval('B-2');
      expect(editing(cubit).toRemove, 1);
      expect(editing(cubit).canSave, isFalse);
      await cubit.save();
      expect(await saved(), five);

      cubit.toggleRemoval('D-4');
      expect(editing(cubit).canSave, isTrue);
      await cubit.save();
      expect(await saved(), ['A-1', 'C-3', 'E-5', '3M ESPE', 'Filtek Z350']);
    });

    test('back returns to the lines and removes nothing', () async {
      final cubit = build()..toggle(0);
      await cubit.save();
      cubit
        ..toggleRemoval('A-1')
        ..back();
      expect(editing(cubit).full, isFalse);
      expect(editing(cubit).removing, isEmpty);
      expect(editing(cubit).chosen, ['3M ESPE']);
    });

    test('a text removed meanwhile in the dashboard makes the room', () async {
      final cubit = build()..toggle(0);
      await cubit.save();
      cubit.toggleRemoval('A-1');
      await server.setRecognitionTexts(9, ['B-2', 'C-3']);
      await cubit.save();
      expect(await saved(), ['B-2', 'C-3', '3M ESPE']);
    });
  });

  test("the server's warnings come with the saved product", () async {
    await server.setRecognitionTexts(13, ['Filtek Z350']);
    final cubit = build()..toggle(1);
    await cubit.save();
    expect((cubit.state as BoxTextSaved).product.warnings, hasLength(1));
  });

  blocTest<BoxTextCubit, BoxTextState>(
    'offline: the error, the ticks stay, and trying again saves',
    build: build,
    act: (c) async {
      c.toggle(1);
      server.offline = true;
      await c.save();
      server.offline = false;
      await c.save();
    },
    skip: 1,
    expect: () => [
      isA<BoxTextEditing>().having((s) => s.saving, 'saving', true),
      isA<BoxTextEditing>()
          .having((s) => s.error?.type, 'error', ApiErrorType.network)
          .having((s) => s.chosen, 'chosen', ['Filtek Z350']),
      isA<BoxTextEditing>()
          .having((s) => s.saving, 'saving', true)
          .having((s) => s.error, 'error', isNull),
      isSaved(['Filtek Z350']),
    ],
  );
}
