import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// What the worker chose on the unknown-code sheet.
enum UnknownCodeChoice { searchByName, scanAgain }

/// "لم نجد منتجاً بهذا الرمز", the code, and the two ways on. Closing the
/// sheet any other way means "scan again".
Future<UnknownCodeChoice> showUnknownCodeSheet(
  BuildContext context, {
  required String code,
}) async {
  final l10n = context.l10n;
  final choice = await showAppBottomSheet<UnknownCodeChoice>(
    context: context,
    title: l10n.scanUnknownTitle,
    actions: [
      Builder(
        builder: (context) => AppButton(
          label: l10n.scanSearchByName,
          icon: Icons.search_rounded,
          expand: true,
          onPressed: () =>
              Navigator.of(context).pop(UnknownCodeChoice.searchByName),
        ),
      ),
      Builder(
        builder: (context) => AppButton(
          label: l10n.scanAgain,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () =>
              Navigator.of(context).pop(UnknownCodeChoice.scanAgain),
        ),
      ),
    ],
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
          l10n.scanUnknownMessage,
          style: context.typo.body.copyWith(color: context.colors.muted),
        ),
      ],
    ),
  );
  return choice ?? UnknownCodeChoice.scanAgain;
}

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
