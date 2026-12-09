import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/features/gallery/ui/screens/gallery_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/test_app.dart';

const _sections = [
  'AppButton',
  'AppSearchField',
  'ScanButton',
  'StockBadge',
  'PriceText',
  'ProductThumb',
  'ProductCard',
  'QuantityStepper',
  'SegmentedSwitch',
  'CurrencyToggle',
  'HeroSummaryCard',
  'BottomPillNav',
  'AppBottomSheet',
  'SectionHeader',
  'EmptyState',
  'ErrorState',
  'LoadingSkeleton',
  'ChoiceChips',
  'MoneyField',
  'StatusBanner',
  'ConfirmDialog',
  'ConfirmSheet',
];

Widget _gallery() => testScope(
  child: Builder(
    builder: (context) => MaterialApp(
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: context.watch<ThemeCubit>().state,
      home: const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: Size(400, 900)),
        child: GalleryScreen(),
      ),
    ),
  ),
);

final Finder _listScrollable = find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

void main() {
  testWidgets('lists every component section', (tester) async {
    await tester.pumpWidget(_gallery());
    for (final title in _sections) {
      await tester.scrollUntilVisible(
        find.text(title),
        300,
        scrollable: _listScrollable,
      );
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('switches theme mode and text size from the top bar', (
    tester,
  ) async {
    await tester.pumpWidget(_gallery());
    await tester.tap(find.text('داكن'));
    // One frame rebuilds the app with the new mode, the next finishes the
    // theme cross-fade.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final context = tester.element(find.byType(GalleryScreen));
    expect(Theme.of(context).brightness, Brightness.dark);

    await tester.tap(find.text('130%'));
    await tester.pump();
    final body = tester.element(find.text('AppButton'));
    expect(MediaQuery.textScalerOf(body).scale(10), closeTo(13, 0.001));
  });

  testWidgets('opens the sample bottom sheet', (tester) async {
    await tester.pumpWidget(_gallery());
    await tester.scrollUntilVisible(
      find.text('فتح نافذة سفلية'),
      300,
      scrollable: _listScrollable,
    );
    await tester.tap(find.text('فتح نافذة سفلية'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('حفظ السعر'), findsWidgets);
    await tester.tap(find.text('حفظ السعر').last);
    await tester.pump(const Duration(seconds: 1));
  });
}
