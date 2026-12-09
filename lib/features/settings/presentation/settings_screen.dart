import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/app/navigation/app_routes.dart';
import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/section_header.dart';
import 'package:dental_warehouse/core/design_system/components/segmented_switch.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/permissions/role.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Account, theme mode and sign out.
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final user = ref.watch(sessionControllerProvider).value;
    final mode = ref.watch(themeModeControllerProvider);
    final isDev = ref.watch(appConfigProvider).isDev;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.s16),
        children: [
          if (user != null) ...[
            SectionHeader(title: l10n.account),
            const SizedBox(height: AppSpacing.s8),
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.cardAll,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: typo.title),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    user.email,
                    textDirection: TextDirection.ltr,
                    style: typo.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(switch (user.role) {
                    Role.worker => l10n.roleWorker,
                    Role.admin => l10n.roleAdmin,
                  }, style: typo.label.copyWith(color: colors.primaryStrong)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
          ],
          SectionHeader(title: l10n.appearance),
          const SizedBox(height: AppSpacing.s8),
          SegmentedSwitch<ThemeMode>(
            options: [
              SegmentOption(value: ThemeMode.system, label: l10n.themeSystem),
              SegmentOption(value: ThemeMode.light, label: l10n.themeLight),
              SegmentOption(value: ThemeMode.dark, label: l10n.themeDark),
            ],
            selected: mode,
            onChanged: ref.read(themeModeControllerProvider.notifier).select,
          ),
          const SizedBox(height: AppSpacing.s32),
          AppButton(
            key: const Key('settings.signOut'),
            label: l10n.signOut,
            icon: Icons.logout_rounded,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () =>
                ref.read(sessionControllerProvider.notifier).signOut(),
          ),
          if (isDev) ...[
            const SizedBox(height: AppSpacing.s32),
            SectionHeader(title: l10n.developerTools),
            const SizedBox(height: AppSpacing.s8),
            AppButton(
              label: l10n.openGallery,
              variant: AppButtonVariant.ghost,
              onPressed: () => context.push(AppRoutes.gallery),
            ),
          ],
        ],
      ),
    );
  }
}
