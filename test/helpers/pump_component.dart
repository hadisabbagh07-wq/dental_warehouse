import 'package:dental_warehouse/core/design_system/theme/app_theme.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Narrowest phone width we support, in logical pixels.
const phoneWidth = 360.0;

/// Wraps [child] like the real app: Arabic, RTL, app theme.
Widget componentHost(
  Widget child, {
  bool dark = false,
  double textScale = 1,
  Key? boundaryKey,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: appLocale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: RepaintBoundary(
                key: boundaryKey,
                child: Container(
                  width: phoneWidth,
                  color: Theme.of(context).scaffoldBackgroundColor,
                  padding: const EdgeInsetsDirectional.all(16),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

extension PumpComponent on WidgetTester {
  /// Pumps [child] at phone width. Layout overflow fails the test.
  Future<void> pumpComponent(
    Widget child, {
    bool dark = false,
    double textScale = 1,
    Key? boundaryKey,
  }) async {
    view
      ..physicalSize = const Size(phoneWidth + 40, 2400)
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    await pumpWidget(
      componentHost(
        child,
        dark: dark,
        textScale: textScale,
        boundaryKey: boundaryKey,
      ),
    );
    await pump();
  }

  /// Accessibility checks from CLAUDE.md section 6: 48dp targets,
  /// labelled tap targets and text contrast.
  Future<void> expectAccessible() async {
    await expectLater(this, meetsGuideline(androidTapTargetGuideline));
    await expectLater(this, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(this, meetsGuideline(textContrastGuideline));
  }

  /// Renders [child] at text scale 1.3 in both themes; any overflow throws.
  Future<void> expectNoOverflowAtLargeText(Widget child) async {
    for (final dark in [false, true]) {
      await pumpComponent(child, dark: dark, textScale: 1.3);
      expect(takeException(), isNull);
    }
  }
}

/// Wraps a full screen like the real app: Arabic, RTL, app theme.
Widget screenHost(Widget screen, {bool dark = false, double textScale = 1}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: appLocale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: screen,
      ),
    ),
  );
}

/// A small phone screen (360 x 740), the size screens are designed for.
extension PumpScreen on WidgetTester {
  void usePhoneScreen() {
    view
      ..physicalSize = const Size(phoneWidth, 740)
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
  }
}
