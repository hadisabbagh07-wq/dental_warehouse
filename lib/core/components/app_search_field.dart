import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Product search box with a clear button and an optional scan action.
class AppSearchField extends StatefulWidget {
  const new({
    this.controller,
    this.focusNode,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onScan,
    this.scanEnabled = true,
    this.enabled = true,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController? controller;

  /// To focus the field from outside ("بحث بالاسم" after a scan).
  final FocusNode? focusNode;

  /// Defaults to "ابحث باسم المنتج أو الرمز".
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Shows a [ScanButton] beside the field when set.
  final VoidCallback? onScan;

  /// False shows the scan button disabled (for example before the camera
  /// phase) while the field stays usable.
  final bool scanEnabled;
  final bool enabled;
  final bool autofocus;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  TextEditingController? _own;
  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(AppSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.controller ?? _own;
    if (old != _controller) {
      old?.removeListener(_onText);
      _controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    _own?.dispose();
    super.dispose();
  }

  void _onText() => setState(() {});

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final hasText = _controller.text.isNotEmpty;
    final field = TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: TextInputAction.search,
      style: context.typo.body,
      decoration: InputDecoration(
        hintText: widget.hintText ?? l10n.searchHint,
        prefixIcon: Icon(Icons.search_rounded, color: colors.muted),
        suffixIcon: hasText && widget.enabled
            ? IconButton(
                onPressed: _clear,
                tooltip: l10n.clearSearch,
                icon: Icon(Icons.close_rounded, color: colors.muted),
              )
            : null,
        constraints: const BoxConstraints(
          minHeight: KSpacing.minTouchTarget + KSpacing.s4,
        ),
      ),
    );
    if (widget.onScan == null) return field;
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: KSpacing.s8),
        ScanButton(
          onPressed: widget.enabled && widget.scanEnabled
              ? widget.onScan
              : null,
          size: KSpacing.minTouchTarget + KSpacing.s4,
        ),
      ],
    );
  }
}
