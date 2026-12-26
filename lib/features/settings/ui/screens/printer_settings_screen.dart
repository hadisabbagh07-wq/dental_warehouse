import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/print_failure_text.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_cubit.dart';
import 'package:dental_warehouse/features/settings/ui/widgets/admin_only_note_widget.dart';
import 'package:dental_warehouse/features/settings/ui/widgets/cash_drawer_switch_widget.dart';
import 'package:dental_warehouse/features/settings/ui/widgets/usb_printers_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// "الطابعة": the printer of this device. Works offline. Every seller
/// connects it; the paper width and the cash drawer are read-only for
/// everyone but an admin.
class PrinterSettingsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<PrinterSettingsCubit>();
      unawaited(cubit.refresh());
      return cubit;
    },
    child: const _PrinterSettingsView(),
  );
}

class _PrinterSettingsView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PrinterSettingsCubit>();
    final canManage =
        context.watch<SessionCubit>().state.user?.can(
          Permission.managePrinter,
        ) ??
        false;
    return BlocConsumer<PrinterSettingsCubit, PrinterSettingsState>(
      listenWhen: (before, after) =>
          before.printing && after.result is PrintDone,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.printerTestSent))),
      builder: (context, state) {
        final settings = state.settings;
        const gap = SizedBox(height: KSpacing.s8);
        const sectionGap = SizedBox(height: KSpacing.s24);
        return Scaffold(
          appBar: AppBar(title: Text(l10n.printerTitle)),
          body: ListView(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            children: [
              SectionHeader(title: l10n.printerUsbSection),
              gap,
              UsbPrintersWidget(state: state, onChosen: cubit.choose),
              sectionGap,
              SectionHeader(title: l10n.printerPaperSection),
              gap,
              SegmentedSwitch<PaperWidth>(
                options: [
                  SegmentOption(
                    value: PaperWidth.mm80,
                    label: l10n.printerPaper80,
                  ),
                  SegmentOption(
                    value: PaperWidth.mm58,
                    label: l10n.printerPaper58,
                  ),
                ],
                selected: settings.paper,
                onChanged: canManage ? cubit.setPaper : null,
              ),
              if (!canManage) ...[gap, const AdminOnlyNoteWidget()],
              sectionGap,
              CashDrawerSwitchWidget(
                value: settings.openDrawer,
                onChanged: canManage
                    ? (on) => cubit.setOpenDrawer(on: on)
                    : null,
              ),
              sectionGap,
              if (state.result case PrintFailed(:final failure)) ...[
                StatusBanner(
                  message: printFailureText(l10n, failure),
                  onRetry: cubit.printTestPage,
                ),
                const SizedBox(height: KSpacing.s12),
              ],
              AppButton(
                key: const Key('printer.test'),
                label: l10n.printerPrintTest,
                icon: Icons.print_rounded,
                expand: true,
                isLoading: state.printing,
                onPressed: settings.usb == null ? null : cubit.printTestPage,
              ),
              if (settings.usb == null) ...[
                gap,
                Text(
                  l10n.printerChooseFirst,
                  textAlign: TextAlign.center,
                  style: context.typo.label.copyWith(
                    color: context.colors.muted,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
