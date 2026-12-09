import 'package:dental_warehouse/core/utils/responsive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<BuildContext> _contextAt(WidgetTester tester, double width) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: Size(width, 800)),
      child: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  group('ScreenSize.forWidth', () {
    test('uses the 600 and 840 breakpoints', () {
      expect(ScreenSize.forWidth(0), ScreenSize.compact);
      expect(ScreenSize.forWidth(599.9), ScreenSize.compact);
      expect(ScreenSize.forWidth(600), ScreenSize.medium);
      expect(ScreenSize.forWidth(839.9), ScreenSize.medium);
      expect(ScreenSize.forWidth(840), ScreenSize.expanded);
    });
  });

  testWidgets('phone width: compact, percentages and two columns', (
    tester,
  ) async {
    final context = await _contextAt(tester, 400);
    expect(context.screenWidth, 400);
    expect(context.screenSize, ScreenSize.compact);
    expect(context.widthPercent(50), 200);
    expect(context.widthPercent(0), 0);
    expect(context.gridColumns(), 2);
    expect(context.constrainedWidth(420), 400);
  });

  testWidgets('tablet widths pick medium and expanded columns', (tester) async {
    var context = await _contextAt(tester, 700);
    expect(context.screenSize, ScreenSize.medium);
    expect(context.gridColumns(), 3);
    expect(context.constrainedWidth(420), 420);

    context = await _contextAt(tester, 1024);
    expect(context.gridColumns(compact: 1, medium: 2, expanded: 5), 5);
  });

  testWidgets('an out-of-range percent is a programming error', (tester) async {
    final context = await _contextAt(tester, 400);
    expect(() => context.widthPercent(120), throwsAssertionError);
  });
}
