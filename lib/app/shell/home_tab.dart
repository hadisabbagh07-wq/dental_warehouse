import 'package:dental_warehouse/app/navigation/app_routes.dart';
import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/empty_state.dart';
import 'package:dental_warehouse/core/design_system/components/section_header.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/permissions/permission.dart';
import 'package:dental_warehouse/core/permissions/role.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Home tab: greeting, quick actions the user may take, and the place
/// where the daily summary will appear.
class HomeTab extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final user = ref.watch(sessionControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    final actions = [
      if (user.can(Permission.createSalesInvoice))
        AppButton(
          label: l10n.newSaleInvoice,
          icon: Icons.point_of_sale_rounded,
          onPressed: () => context.push(AppRoutes.newSale),
        ),
      if (user.can(Permission.createPurchaseInvoice))
        AppButton(
          label: l10n.newPurchaseInvoice,
          icon: Icons.local_shipping_outlined,
          variant: AppButtonVariant.secondary,
          onPressed: () => context.push(AppRoutes.newPurchase),
        ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.s16,
            end: AppSpacing.s16,
            top: AppSpacing.s16,
            bottom: AppSpacing.bottomNavClearance,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.greeting(user.name),
                          style: typo.headline,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.s12,
                          vertical: AppSpacing.s4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryTint,
                          borderRadius: AppRadii.pillAll,
                        ),
                        child: Text(
                          switch (user.role) {
                            Role.worker => l10n.roleWorker,
                            Role.admin => l10n.roleAdmin,
                          },
                          style: typo.label.copyWith(
                            color: colors.primaryStrong,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('home.settings'),
                  tooltip: l10n.settingsTitle,
                  onPressed: () => context.push(AppRoutes.settings),
                  icon: Icon(Icons.settings_outlined, color: colors.ink),
                ),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s24),
              SectionHeader(title: l10n.quickActions),
              const SizedBox(height: AppSpacing.s12),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: actions,
              ),
            ],
            const SizedBox(height: AppSpacing.s32),
            EmptyState(
              icon: Icons.insights_rounded,
              title: l10n.homeEmptyTitle,
              message: l10n.homeEmptyMessage,
            ),
          ],
        ),
      ),
    );
  }
}
