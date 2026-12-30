import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// "نصوص العلبة": up to 5 texts printed on the box, one field each.
/// Shared by "إضافة منتج" and the sheet of a saved product.
class RecognitionTextsFieldsWidget extends StatefulWidget {
  const new({
    required this.initial,
    required this.enabled,
    required this.onChanged,
    this.errorText,
    super.key,
  });

  /// The rows to start with; the widget keeps them from then on.
  final List<String> initial;
  final bool enabled;
  final ValueChanged<List<String>> onChanged;

  /// Shown once under the list: the server refuses the list as a whole.
  final String? errorText;

  @override
  State<RecognitionTextsFieldsWidget> createState() =>
      _RecognitionTextsFieldsState();
}

class _RecognitionTextsFieldsState extends State<RecognitionTextsFieldsWidget> {
  late final List<TextEditingController> _rows = [
    for (final text in widget.initial) TextEditingController(text: text),
  ];

  /// The row just added takes the focus.
  TextEditingController? _added;

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _changed() => widget.onChanged([for (final r in _rows) r.text]);

  void _add() {
    setState(() => _rows.add(_added = TextEditingController()));
    _changed();
  }

  void _remove(TextEditingController row) {
    setState(() => _rows.remove(row));
    _changed();
    // Its field is still on screen until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typo = context.typo;
    final colors = context.colors;
    final error = widget.errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.recognitionTextsHint(RecognitionTexts.max),
          style: typo.label.copyWith(color: colors.muted),
        ),
        const SizedBox(height: KSpacing.s12),
        for (final (i, row) in _rows.indexed)
          Padding(
            key: ObjectKey(row),
            padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
            child: Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: l10n.boxTextLine(i + 1),
                    showLabel: false,
                    controller: row,
                    ltr: true,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(
                        RecognitionTexts.maxLength,
                      ),
                    ],
                    autofocus: row == _added,
                    enabled: widget.enabled,
                    onChanged: (_) => _changed(),
                  ),
                ),
                IconButton(
                  tooltip: l10n.recognitionTextRemove(i + 1),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: widget.enabled ? () => _remove(row) : null,
                ),
              ],
            ),
          ),
        if (error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: typo.label.copyWith(color: colors.onDangerTint),
            ),
          ),
          const SizedBox(height: KSpacing.s8),
        ],
        if (_rows.length < RecognitionTexts.max)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.recognitionTextAdd,
              icon: Icons.add_rounded,
              variant: AppButtonVariant.secondary,
              onPressed: widget.enabled ? _add : null,
            ),
          ),
      ],
    );
  }
}
