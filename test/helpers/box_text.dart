import 'package:dental_warehouse/core/components/box_text_sheet.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'customers_app.dart' show settle;
import 'scan_fakes.dart';

/// Printed on a box no product is named after.
const boxPrint = 'Zirkonzahn Prettau\n7018A2\nREF 99-K\nصنع في إيطاليا';

/// What the sheet offers of it: the Latin lines.
const boxLines = ['Zirkonzahn Prettau', '7018A2', 'REF 99-K'];

final Finder boxSheet = find.byType(BoxTextSheet);
final Finder boxFields = find.descendant(
  of: boxSheet,
  matching: find.byType(TextField),
);
final Finder boxChecks = find.descendant(
  of: boxSheet,
  matching: find.byType(Checkbox),
);

Future<void> tapShown(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// From the search field: photographs a box printed with [print]. The
/// server suggests product [match] weakly, or nothing.
Future<void> photographBox(
  WidgetTester tester, {
  String print = boxPrint,
  int? match,
}) async {
  (sl<RecognitionRepo>() as FakeRecognitionRepo).answer = Success([
    if (match != null)
      RecognitionCandidate(
        productId: match,
        score: .33,
        source: RecognitionSource.similarity,
      ),
  ]);
  (sl<PhotoTextReader>() as FakePhotoTextReader).text = print;
  await tester.tap(find.byType(ScanButton));
  await settle(tester);
  await tapShown(tester, find.text('لا يوجد رمز؟ صوّر المنتج'));
  await tapShown(tester, find.text('التقط صورة'));
}

/// Photographs the box, goes to "بحث بالاسم" and searches [name].
Future<void> searchAfterPhoto(WidgetTester tester, String name) async {
  await photographBox(tester);
  await tapShown(tester, find.text('بحث بالاسم'));
  await tester.enterText(find.byType(TextField).first, name);
  await settle(tester);
}
