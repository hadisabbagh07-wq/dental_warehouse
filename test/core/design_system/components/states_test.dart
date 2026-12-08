import 'package:dental_warehouse/core/design_system/components/empty_state.dart';
import 'package:dental_warehouse/core/design_system/components/error_state.dart';
import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/components/section_header.dart';
import 'package:dental_warehouse/core/design_system/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  group('SectionHeader', () {
    testWidgets('title is a header; action is a 48dp button', (tester) async {
      var taps = 0;
      await tester.pumpComponent(
        SectionHeader(
          title: 'المنتجات',
          actionLabel: 'عرض الكل',
          onAction: () => taps++,
        ),
      );
      expect(
        tester.getSemantics(find.text('المنتجات')).flagsCollection.isHeader,
        isTrue,
      );
      await tester.tap(find.text('عرض الكل'));
      expect(taps, 1);
      await tester.expectAccessible();
      await tester.pumpComponent(const SectionHeader(title: 'المنتجات'));
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('EmptyState', () {
    testWidgets('tells the user what to do, with an optional action', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpComponent(
        EmptyState(
          icon: Icons.search_off_rounded,
          title: 'لا توجد منتجات مطابقة',
          message: 'جرّب اسماً آخر أو امسح المنتج بالكاميرا.',
          actionLabel: 'مسح المنتج',
          onAction: () => taps++,
        ),
      );
      await tester.tap(find.text('مسح المنتج'));
      expect(taps, 1);
      await tester.expectAccessible();

      await tester.pumpComponent(
        const EmptyState(icon: Icons.inbox, title: 'لا فواتير', message: 'م'),
      );
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('ErrorState', () {
    testWidgets('what happened plus retry', (tester) async {
      var retries = 0;
      await tester.pumpComponent(
        ErrorState(
          title: 'تعذّر تحميل المنتجات',
          message: 'حدث خطأ في الخادم.',
          onRetry: () => retries++,
        ),
      );
      expect(find.text('حدث خطأ في الخادم.'), findsOneWidget);
      await tester.tap(find.text('إعادة المحاولة'));
      expect(retries, 1);
      await tester.expectAccessible();
    });

    testWidgets('offline uses the standard copy', (tester) async {
      await tester.pumpComponent(
        ErrorState.offline(onRetry: () {}, retryLabel: 'تحديث'),
        dark: true,
      );
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.text('تحديث'), findsOneWidget);
      await tester.expectAccessible();
    });

    testWidgets('no overflow at 1.3', (tester) async {
      await tester.expectNoOverflowAtLargeText(
        ErrorState.offline(onRetry: () {}),
      );
    });
  });

  group('LoadingSkeleton', () {
    testWidgets('announces loading once and renders n cards', (tester) async {
      await tester.pumpComponent(const LoadingSkeleton(count: 3));
      expect(find.byType(ProductCardSkeleton), findsNWidgets(3));
      expect(find.bySemanticsLabel('جارٍ التحميل'), findsOneWidget);
    });

    testWidgets('pulses unless reduce motion is on', (tester) async {
      await tester.pumpWidget(componentHost(const SkeletonBox(width: 40)));
      // componentHost turns animations off: the box is fully opaque.
      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(SkeletonBox),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SkeletonBox(width: 40)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      final pulsing = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(SkeletonBox),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(pulsing.opacity.value, lessThan(1));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
