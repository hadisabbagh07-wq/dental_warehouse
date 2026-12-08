import 'package:dental_warehouse/core/design_system/theme/app_colors.dart';
import 'package:dental_warehouse/core/design_system/theme/app_elevation.dart';
import 'package:dental_warehouse/core/design_system/theme/app_theme.dart';
import 'package:dental_warehouse/core/design_system/theme/app_typography.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_typography_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/contrast.dart';

void main() {
  for (final (name, theme, colors) in [
    ('light', AppTheme.light(), AppColors.light),
    ('dark', AppTheme.dark(), AppColors.dark),
  ]) {
    group('$name theme', () {
      test('carries every extension and the Arabic font', () {
        expect(theme.extension<AppColors>(), same(colors));
        expect(theme.extension<AppTypography>(), isNotNull);
        expect(theme.extension<AppElevation>(), isNotNull);
        expect(theme.textTheme.bodyMedium!.fontFamily, AppFonts.family);
        expect(theme.useMaterial3, isTrue);
      });

      test('prices use tabular figures', () {
        final typo = theme.extension<AppTypography>()!;
        for (final style in [typo.price, typo.priceLarge, typo.priceSmall]) {
          expect(
            style.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );
        }
      });

      test('small text pairs meet WCAG AA (4.5:1)', () {
        final pairs = <String, (Color, Color)>{
          'ink on surface': (colors.ink, colors.surface),
          'ink on background': (colors.ink, colors.background),
          'ink on surfaceAlt': (colors.ink, colors.surfaceAlt),
          'muted on surface': (colors.muted, colors.surface),
          'muted on surfaceAlt': (colors.muted, colors.surfaceAlt),
          'primaryStrong on surface': (colors.primaryStrong, colors.surface),
          'primaryStrong on primaryTint': (
            colors.primaryStrong,
            colors.primaryTint,
          ),
          'onPrimary on primaryFill (button)': (
            colors.onPrimary,
            colors.primaryFill,
          ),
          'onDarkButton on darkButton': (
            colors.onDarkButton,
            colors.darkButton,
          ),
          'onSuccessTint on successTint': (
            colors.onSuccessTint,
            colors.successTint,
          ),
          'onWarningTint on warningTint': (
            colors.onWarningTint,
            colors.warningTint,
          ),
          'onDangerTint on dangerTint': (
            colors.onDangerTint,
            colors.dangerTint,
          ),
          'onHero on heroStart': (colors.onHero, colors.heroStart),
          'onHero on heroEnd': (colors.onHero, colors.heroEnd),
          'nav foreground on nav': (colors.navForeground, colors.navBackground),
          'nav muted on nav': (colors.navForegroundMuted, colors.navBackground),
        };
        for (final MapEntry(key: label, value: (fg, bg)) in pairs.entries) {
          expect(
            contrastRatio(fg, bg),
            greaterThanOrEqualTo(aaNormal),
            reason: '$name: $label',
          );
        }
      });

      test('large text and icon pairs meet WCAG AA (3:1)', () {
        final pairs = <String, (Color, Color)>{
          'primary icon on surface': (colors.primary, colors.surface),
          'danger icon on surface': (colors.danger, colors.surface),
          'success icon on surface': (colors.success, colors.surface),
          for (final (i, tint) in colors.categoryTints.indexed)
            'category $i initials': (tint.foreground, tint.background),
        };
        for (final MapEntry(key: label, value: (fg, bg)) in pairs.entries) {
          expect(
            contrastRatio(fg, bg),
            greaterThanOrEqualTo(aaLarge),
            reason: '$name: $label',
          );
        }
      });
    });
  }

  test('there are five category tints in each theme', () {
    expect(AppColors.light.categoryTints, hasLength(5));
    expect(AppColors.dark.categoryTints, hasLength(5));
  });

  test('extensions lerp without throwing', () {
    final mid = AppColors.light.lerp(AppColors.dark, 0.5);
    expect(mid.categoryTints, hasLength(5));
    expect(AppColors.light.lerp(null, 0.5), same(AppColors.light));
    expect(AppColors.light.copyWith(), same(AppColors.light));
    final typo = AppTypography.withColors(ink: colorsInk, muted: colorsMuted);
    expect(typo.lerp(typo, 0.5).body.fontSize, typo.body.fontSize);
    expect(typo.lerp(null, 0.5), same(typo));
    expect(typo.copyWith(), same(typo));
    expect(AppElevation.light.lerp(AppElevation.dark, 0.2), AppElevation.light);
    expect(AppElevation.light.lerp(AppElevation.dark, 0.8), AppElevation.dark);
    expect(AppElevation.light.copyWith(), same(AppElevation.light));
  });

  test('hero gradient follows the reading direction', () {
    final rtl = AppColors.light.heroGradient(TextDirection.rtl);
    final ltr = AppColors.light.heroGradient(TextDirection.ltr);
    expect(rtl.begin, Alignment.topRight);
    expect(ltr.begin, Alignment.topLeft);
  });

  testWidgets('context helpers read the active theme', (tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(captured.colors, same(AppColors.dark));
    expect(captured.typo.body.color, AppColors.dark.ink);
    expect(captured.elevation, same(AppElevation.dark));
  });
}

final Color colorsInk = AppColors.light.ink;
final Color colorsMuted = AppColors.light.muted;
