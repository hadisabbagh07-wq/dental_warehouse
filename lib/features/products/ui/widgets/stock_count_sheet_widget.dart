import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/stock_count/stock_count_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// "تعديل الكمية": corrects the stock of [product] to a counted number.
/// Answers the new quantity; null when closed without saving.
Future<int?> showStockCountSheet(BuildContext context, ProductModel product) =>
    showAppSheet<int>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) => sl<StockCountCubit>(param1: product),
        child: StockCountSheetWidget(
          name: product.name,
          baseUnit: product.baseUnit?.name,
        ),
      ),
    );

class StockCountSheetWidget extends StatelessWidget {
  const new({required this.name, this.baseUnit, super.key});

  final String name;

  /// The unit the stock is counted in, when the product has several.
  final String? baseUnit;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<StockCountCubit, StockCountState>(
        listenWhen: (_, state) => state is StockCountSaved,
        listener: (context, state) =>
            Navigator.of(context).pop((state as StockCountSaved).quantity),
        // Once saved the sheet closes as it was.
        buildWhen: (_, state) => state is StockCountEditing,
        builder: (context, state) => state is StockCountEditing
            ? _sheet(context, state)
            : const SizedBox.shrink(),
      );

  Widget _sheet(BuildContext context, StockCountEditing s) {
    final l10n = context.l10n;
    final cubit = context.read<StockCountCubit>();
    const gap = SizedBox(height: KSpacing.s16);
    final unit = baseUnit;
    return AppBottomSheet(
      title: l10n.stockEdit,
      actions: [
        AppButton(
          label: s.changed ? l10n.stockConfirmAgain : l10n.stockSave,
          expand: true,
          isLoading: s.saving,
          onPressed: s.canSave ? () => unawaited(cubit.save()) : null,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.changed) ...[
            StatusBanner.notice(message: l10n.stockChangedMeanwhile(s.current)),
            gap,
          ],
          _CurrentStock(name: name, state: s),
          gap,
          AppTextField(
            label: unit == null ? l10n.stockCounted : l10n.stockCountedIn(unit),
            ltr: true,
            tabularFigures: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            enabled: !s.saving,
            errorText: switch (s.countError) {
              final code? => l10n.fieldError(code),
              null => null,
            },
            onChanged: cubit.setCounted,
          ),
          if (s.difference case final difference?) ...[
            const SizedBox(height: KSpacing.s8),
            _Difference(difference),
          ],
          gap,
          // Chips have no disabled look; the cubit ignores taps while saving.
          ChoiceChips<StockReason>(
            label: l10n.stockReasonLabel,
            options: [
              for (final reason in StockReason.values)
                (value: reason, label: _reasonLabel(l10n, reason)),
            ],
            selected: s.reason,
            onSelected: cubit.setReason,
            errorText: s.reasonMissing && s.reason == null
                ? l10n.stockReasonRequired
                : null,
          ),
          if (s.reason == StockReason.other) ...[
            gap,
            AppTextField(
              label: l10n.stockReasonOtherLabel,
              enabled: !s.saving,
              errorText: s.reasonMissing ? l10n.stockReasonOtherRequired : null,
              onChanged: cubit.setOther,
            ),
          ],
          if (s.error case final error?) ...[
            gap,
            if (error.type == ApiErrorType.network)
              const StatusBanner.offline()
            else
              StatusBanner(message: l10n.errorMessage(error)),
          ],
        ],
      ),
    );
  }

  static String _reasonLabel(AppLocalizations l10n, StockReason reason) =>
      switch (reason) {
        StockReason.count => l10n.stockReasonCount,
        StockReason.damaged => l10n.stockReasonDamaged,
        StockReason.lost => l10n.stockReasonLost,
        StockReason.correction => l10n.stockReasonCorrection,
        StockReason.other => l10n.stockReasonOther,
      };
}

/// The product, the server's quantity and its split into units.
class _CurrentStock extends StatelessWidget {
  const new({required this.name, required this.state});

  final String name;
  final StockCountEditing state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const tabular = [FontFeature.tabularFigures()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name, style: typo.body.copyWith(color: colors.muted)),
        const SizedBox(height: KSpacing.s12),
        MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.stockCurrent,
                  style: typo.bodyStrong.copyWith(color: colors.ink),
                ),
              ),
              Text(
                l10n.stockQuantityPlain(state.current),
                style: typo.title.copyWith(
                  color: colors.ink,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ),
        if (state.breakdown.isNotEmpty)
          Text(
            [
              for (final part in state.breakdown)
                l10n.stockPart(part.name, part.qty),
            ].join('، '),
            style: typo.label.copyWith(
              color: colors.muted,
              fontFeatures: tabular,
            ),
          ),
      ],
    );
  }
}

/// "ستزيد 5" / "ستنقص 3" / "لا تغيير", read aloud as it changes.
class _Difference extends StatelessWidget {
  const new(this.difference);

  final int difference;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final (text, color) = switch (difference) {
      > 0 => (l10n.stockWillAdd(difference), colors.onSuccessTint),
      < 0 => (l10n.stockWillRemove(-difference), colors.onDangerTint),
      _ => (l10n.stockNoChange, colors.muted),
    };
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: context.typo.bodyStrong.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
