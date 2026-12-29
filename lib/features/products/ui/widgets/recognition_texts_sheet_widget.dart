import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/server_warnings.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/recognition_texts/recognition_texts_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_fields_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Edits the recognition texts of [product] (admin). [onSaved] runs as soon
/// as they are saved: the sheet may stay open to show the server's warnings.
Future<void> showRecognitionTextsSheet(
  BuildContext context,
  ProductModel product, {
  required ValueChanged<ProductModel> onSaved,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => sl<RecognitionTextsCubit>(param1: product),
    child: RecognitionTextsSheetWidget(onSaved: onSaved),
  ),
);

class RecognitionTextsSheetWidget extends StatelessWidget {
  const new({required this.onSaved, super.key});

  final ValueChanged<ProductModel> onSaved;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<RecognitionTextsCubit>();
    final texts = cubit.product.recognitionTexts;
    return BlocConsumer<RecognitionTextsCubit, RecognitionTextsState>(
      listener: (context, state) {
        if (state case RecognitionTextsSaved(:final product)) {
          onSaved(product);
          if (product.warnings.isEmpty) Navigator.of(context).pop();
        }
      },
      builder: (context, state) => switch (state) {
        RecognitionTextsSaved(:final product) => AppBottomSheet(
          title: l10n.recognitionTextsSaved,
          actions: [
            AppButton(
              label: l10n.done,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
          child: ServerWarnings(warnings: product.warnings),
        ),
        final RecognitionTextsEditing s => AppBottomSheet(
          title: l10n.recognitionTextsSection,
          actions: [
            AppButton(
              label: l10n.recognitionTextsSave,
              expand: true,
              isLoading: s.saving,
              onPressed: cubit.canSave ? () => unawaited(cubit.save()) : null,
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                cubit.product.name,
                style: context.typo.bodyStrong.copyWith(
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: KSpacing.s4),
              RecognitionTextsFieldsWidget(
                initial: texts.isEmpty ? const [''] : texts,
                enabled: !s.saving,
                onChanged: cubit.edit,
                errorText: switch (s.fieldError) {
                  final error? => l10n.fieldError(error),
                  null => null,
                },
              ),
              if (s.error case final error?) ...[
                const SizedBox(height: KSpacing.s16),
                if (error.type == ApiErrorType.network)
                  const StatusBanner.offline()
                else
                  StatusBanner(message: l10n.errorMessage(error)),
              ],
            ],
          ),
        ),
      },
    );
  }
}
