import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scan_candidate_widget.dart';
import 'package:material_ui/material_ui.dart';

/// What the worker chose on a scanner sheet.
sealed class ScanSheetChoice {
  const new();
}

/// "بحث بالاسم".
final class ScanSheetSearch extends ScanSheetChoice {
  const new();
}

/// "مسح مرة أخرى", or the sheet was closed any other way.
final class ScanSheetAgain extends ScanSheetChoice {
  const new();
}

/// One of the candidates.
final class ScanSheetProduct extends ScanSheetChoice {
  const new(this.product);

  final ProductModel product;
}

/// "لم نجد منتجاً بهذا الرمز", the code, and the two ways on. [onInvoice]:
/// opened from a return, where the other way is the invoice's own list.
Future<ScanSheetChoice> showUnknownCodeSheet(
  BuildContext context, {
  required String code,
  bool onInvoice = false,
}) async {
  final l10n = context.l10n;
  final choice = await showAppBottomSheet<ScanSheetChoice>(
    context: context,
    title: l10n.scanUnknownTitle,
    actions: _waysOn(l10n, fromList: onInvoice),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          code,
          textDirection: TextDirection.ltr,
          style: context.typo.price.copyWith(color: context.colors.ink),
        ),
        const SizedBox(height: KSpacing.s8),
        Text(
          onInvoice ? l10n.returnScanUnknownMessage : l10n.scanUnknownMessage,
          style: context.typo.body.copyWith(color: context.colors.muted),
        ),
      ],
    ),
  );
  return choice ?? const ScanSheetAgain();
}

/// The server is not sure which product was scanned: tapping one adds it.
Future<ScanSheetChoice> showCandidatesSheet(
  BuildContext context, {
  required List<ProductModel> candidates,
}) async {
  final l10n = context.l10n;
  final choice = await showAppBottomSheet<ScanSheetChoice>(
    context: context,
    title: l10n.photoPickTitle,
    actions: _waysOn(l10n),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.scanChooseHint,
          style: context.typo.body.copyWith(color: context.colors.muted),
        ),
        for (final product in candidates) ...[
          const SizedBox(height: KSpacing.s8),
          Builder(
            builder: (context) => ScanCandidateWidget(
              product: product,
              onTap: () => Navigator.of(context).pop(ScanSheetProduct(product)),
            ),
          ),
        ],
      ],
    ),
  );
  return choice ?? const ScanSheetAgain();
}

List<Widget> _waysOn(AppLocalizations l10n, {bool fromList = false}) => [
  Builder(
    builder: (context) => AppButton(
      label: fromList ? l10n.scanPickFromInvoice : l10n.scanSearchByName,
      icon: fromList ? Icons.list_rounded : Icons.search_rounded,
      expand: true,
      onPressed: () => Navigator.of(context).pop(const ScanSheetSearch()),
    ),
  ),
  Builder(
    builder: (context) => AppButton(
      label: l10n.scanAgain,
      variant: AppButtonVariant.secondary,
      expand: true,
      onPressed: () => Navigator.of(context).pop(const ScanSheetAgain()),
    ),
  ),
];

/// Typing the code from a damaged label. Returns the text, or null.
Future<String?> showTypeCodeSheet(BuildContext context) => showAppSheet<String>(
  context: context,
  builder: (_) => const _TypeCodeSheet(),
);

class _TypeCodeSheet extends StatefulWidget {
  const new();

  @override
  State<_TypeCodeSheet> createState() => _TypeCodeSheetState();
}

class _TypeCodeSheetState extends State<_TypeCodeSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _text.text.trim();
    if (text.isNotEmpty) Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppBottomSheet(
      title: l10n.scanTypeCode,
      actions: [
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => AppButton(
            label: l10n.scanFind,
            icon: Icons.search_rounded,
            expand: true,
            onPressed: value.text.trim().isEmpty ? null : _submit,
          ),
        ),
      ],
      child: AppTextField(
        label: l10n.scanCodeLabel,
        hintText: l10n.scanCodeHint,
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.visiblePassword,
        onSubmitted: (_) => _submit(),
      ),
    );
  }
}
