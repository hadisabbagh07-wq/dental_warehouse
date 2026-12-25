import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_shell/nav_clearance.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_cubit.dart';
import 'package:dental_warehouse/features/home/ui/widgets/daily_sales_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Home tab: greeting, quick actions the user may take, and today's sales.
class HomeScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => sl<DailySalesCubit>(),
    child: const _HomeView(),
  );
}

class _HomeView extends StatefulWidget {
  const new();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  bool _onScreen = false;

  /// The tab stays alive behind the other tabs and behind pages opened over
  /// it (a sale), and its tickers stop there. So tickers starting again
  /// means home is back on screen: reload, a sale may have been finalized.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) {
      unawaited(context.read<DailySalesCubit>().load());
    }
    _onScreen = onScreen;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final user = context.watch<SessionCubit>().state.user;
    if (user == null) return const SizedBox.shrink();

    final actions = [
      if (user.can(Permission.createSalesInvoice))
        AppButton(
          label: l10n.newSaleInvoice,
          icon: Icons.point_of_sale_rounded,
          onPressed: () => context.pushNamed(Routes.newSaleName),
        ),
      if (user.can(Permission.managePurchases))
        AppButton(
          label: l10n.purchasesTitle,
          icon: Icons.local_shipping_outlined,
          variant: AppButtonVariant.secondary,
          onPressed: () => context.pushNamed(Routes.purchasesName),
        ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: context.read<DailySalesCubit>().load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsetsDirectional.only(
              start: KSpacing.s16,
              end: KSpacing.s16,
              top: KSpacing.s16,
              bottom: context.navClearance,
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
                        const SizedBox(height: KSpacing.s4),
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: KSpacing.s12,
                            vertical: KSpacing.s4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryTint,
                            borderRadius: KRadii.pillAll,
                          ),
                          child: Text(
                            switch (user.role) {
                              Role.worker => l10n.roleWorker,
                              Role.admin => l10n.roleAdmin,
                              Role.superAdmin => l10n.roleSuperAdmin,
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
                    onPressed: () => context.pushNamed(Routes.settingsName),
                    icon: Icon(Icons.settings_outlined, color: colors.ink),
                  ),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: KSpacing.s24),
                SectionHeader(title: l10n.quickActions),
                const SizedBox(height: KSpacing.s12),
                Wrap(
                  spacing: KSpacing.s8,
                  runSpacing: KSpacing.s8,
                  children: actions,
                ),
              ],
              const SizedBox(height: KSpacing.s32),
              const DailySalesWidget(),
            ],
          ),
        ),
      ),
    );
  }
}
