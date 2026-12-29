import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_sheet_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// "نصوص العلبة" on the details page, for an admin only: what the photo
/// recognition looks for on the box besides the name.
class RecognitionTextsCardWidget extends StatelessWidget {
  const new({required this.product, required this.connected, super.key});

  final ProductModel product;
  final bool connected;

  Future<void> _edit(BuildContext context) async {
    final details = context.read<ProductDetailsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.l10n.recognitionTextsSaved;
    await showRecognitionTextsSheet(
      context,
      product,
      onSaved: (product) {
        if (!details.isClosed) details.show(product);
        // With warnings the sheet itself says it.
        if (product.warnings.isNotEmpty) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(saved)));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typo = context.typo;
    final colors = context.colors;
    final texts = product.recognitionTexts;
    return InfoCard(
      title: l10n.recognitionTextsSection,
      children: [
        if (texts.isEmpty)
          Text(
            l10n.recognitionTextsNone,
            style: typo.label.copyWith(color: colors.muted),
          ),
        for (final text in texts)
          Text(
            text,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
        const SizedBox(height: KSpacing.s4),
        AppButton(
          label: texts.isEmpty
              ? l10n.recognitionTextsAdd
              : l10n.recognitionTextsEdit,
          icon: Icons.text_fields_rounded,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: connected ? () => unawaited(_edit(context)) : null,
        ),
      ],
    );
  }
}
