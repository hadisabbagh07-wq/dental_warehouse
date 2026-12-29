import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A text input with a visible label above it and an error line below.
///
/// [isPassword] hides the text and adds a show/hide button. [ltr] is for
/// values typed left to right (email, phone) inside the RTL layout.
class AppTextField extends StatefulWidget {
  const new({
    required this.label,
    this.showLabel = true,
    this.controller,
    this.focusNode,
    this.hintText,
    this.errorText,
    this.isPassword = false,
    this.ltr = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    this.maxLines = 1,
    this.suffixText,
    this.tabularFigures = false,
    this.inputFormatters,
    this.action,
    super.key,
  });

  final String label;

  /// False in a list of like fields under one heading: the label is then
  /// only read by screen readers.
  final bool showLabel;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// Format hint only (for example "name@example.com"), never the label.
  final String? hintText;

  /// Shown under the field in the danger colour; also read by screen
  /// readers when it appears.
  final String? errorText;
  final bool isPassword;
  final bool ltr;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool autofocus;

  /// More than 1 for free text such as notes; the field grows up to it.
  final int maxLines;

  /// A unit shown inside the field (for example a currency).
  final String? suffixText;

  /// Equal-width digits, for amounts (CLAUDE.md section 6).
  final bool tabularFigures;

  /// Rewrites the text as it is typed (for example grouping an amount).
  final List<TextInputFormatter>? inputFormatters;

  /// A button at the end of the field (for example "مسح الباركود"). Not
  /// used together with [isPassword].
  final Widget? action;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final l10n = context.l10n;
    final error = widget.errorText;
    final hasError = error != null && error.isNotEmpty;

    OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
      borderRadius: KRadii.cardAll,
      borderSide: BorderSide(color: color, width: width),
    );

    final field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      obscureText: widget.isPassword && _obscured,
      enableSuggestions: !widget.isPassword,
      autocorrect: !widget.isPassword && !widget.ltr,
      keyboardType: widget.isPassword
          ? TextInputType.visiblePassword
          : widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      inputFormatters: widget.inputFormatters,
      textDirection: widget.ltr || widget.isPassword ? TextDirection.ltr : null,
      textAlign: widget.ltr || widget.isPassword
          ? TextAlign.end
          : TextAlign.start,
      minLines: widget.maxLines > 1 ? 1 : null,
      maxLines: widget.isPassword ? 1 : widget.maxLines,
      style: typo.body.copyWith(
        color: widget.enabled ? colors.ink : colors.muted,
        fontFeatures: widget.tabularFigures
            ? const [FontFeature.tabularFigures()]
            : null,
      ),
      decoration: InputDecoration(
        hintText: widget.hintText,
        suffixText: widget.suffixText,
        hintTextDirection: widget.ltr ? TextDirection.ltr : null,
        enabledBorder: hasError
            ? outline(colors.danger, 1.5)
            : outline(colors.border, 1),
        focusedBorder: hasError
            ? outline(colors.danger, 2)
            : outline(colors.primary, 2),
        disabledBorder: outline(colors.border, 1),
        constraints: const BoxConstraints(
          minHeight: KSpacing.minTouchTarget + KSpacing.s4,
        ),
        suffixIcon: widget.isPassword
            ? IconButton(
                onPressed: widget.enabled
                    ? () => setState(() => _obscured = !_obscured)
                    : null,
                tooltip: _obscured ? l10n.showPassword : l10n.hidePassword,
                icon: Icon(
                  _obscured
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: colors.muted,
                ),
              )
            : widget.action,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showLabel)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
            child: Text(
              widget.label,
              style: typo.bodyStrong.copyWith(color: colors.ink),
            ),
          ),
        Semantics(label: widget.label, child: field),
        if (hasError)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: KSpacing.s8),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: KSpacing.s16 + KSpacing.s4,
                    color: colors.onDangerTint,
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Expanded(
                    child: Text(
                      error,
                      style: typo.label.copyWith(color: colors.onDangerTint),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
