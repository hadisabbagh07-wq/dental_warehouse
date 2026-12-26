import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/settings/ui/widgets/settings_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Account, theme mode, the printer and sign out.
class SettingsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final user = context.watch<SessionCubit>().state.user;
    final mode = context.watch<ThemeCubit>().state;
    final isDev = Statics.config.isDev;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        children: [
          if (user != null) ...[
            SectionHeader(title: l10n.account),
            const SizedBox(height: KSpacing.s8),
            Container(
              padding: const EdgeInsetsDirectional.all(KSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: KRadii.cardAll,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: typo.title),
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    user.email,
                    textDirection: TextDirection.ltr,
                    style: typo.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: KSpacing.s4),
                  Text(switch (user.role) {
                    Role.worker => l10n.roleWorker,
                    Role.admin => l10n.roleAdmin,
                    Role.superAdmin => l10n.roleSuperAdmin,
                  }, style: typo.label.copyWith(color: colors.primaryStrong)),
                ],
              ),
            ),
            const SizedBox(height: KSpacing.s24),
          ],
          SectionHeader(title: l10n.appearance),
          const SizedBox(height: KSpacing.s8),
          SegmentedSwitch<ThemeMode>(
            options: [
              SegmentOption(value: ThemeMode.system, label: l10n.themeSystem),
              SegmentOption(value: ThemeMode.light, label: l10n.themeLight),
              SegmentOption(value: ThemeMode.dark, label: l10n.themeDark),
            ],
            selected: mode,
            onChanged: context.read<ThemeCubit>().select,
          ),
          if (user != null && user.can(Permission.connectPrinter)) ...[
            const SizedBox(height: KSpacing.s24),
            SectionHeader(title: l10n.printing),
            const SizedBox(height: KSpacing.s8),
            SettingsRowWidget(
              icon: Icons.print_rounded,
              title: l10n.printerTitle,
              subtitle: user.can(Permission.managePrinter)
                  ? l10n.printerHint
                  : l10n.printerConnectHint,
              onTap: () => context.pushNamed(Routes.printerSettingsName),
            ),
          ],
          const SizedBox(height: KSpacing.s32),
          AppButton(
            key: const Key('settings.signOut'),
            label: l10n.signOut,
            icon: Icons.logout_rounded,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: context.read<SessionCubit>().signOut,
          ),
          if (isDev) ...[
            const SizedBox(height: KSpacing.s32),
            SectionHeader(title: l10n.developerTools),
            const SizedBox(height: KSpacing.s8),
            AppButton(
              label: l10n.openGallery,
              variant: AppButtonVariant.ghost,
              onPressed: () => context.pushNamed(Routes.galleryName),
            ),
          ],
        ],
      ),
    );
  }
}
