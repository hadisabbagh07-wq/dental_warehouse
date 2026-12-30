import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/server_warnings.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/box_text/box_text_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// "ربط نص العلبة بهذا المنتج": after a photo did not recognize the product
/// (or only weakly) and an admin picked it, offers the [lines] read from the
/// photo, so the next photo of that box finds it.
///
/// Returns at once for a worker, and when there is nothing to offer: no
/// line, or only lines the product already has ([known]).
Future<void> offerBoxTextLink(
  BuildContext context, {
  required int productId,
  required String productName,
  required List<String> lines,
  List<String> known = const [],
}) async {
  final user = context.read<SessionCubit>().state.user;
  if (!(user?.can(Permission.editRecognitionTexts) ?? false)) return;
  final fresh = [
    for (final line in lines)
      if (RecognitionTexts.merge(known, [line]).length > known.length) line,
  ];
  if (fresh.isEmpty) return;
  final messenger = ScaffoldMessenger.of(context);
  final linked = context.l10n.boxTextLinked;
  FocusManager.instance.primaryFocus?.unfocus();
  final saved = await showAppSheet<bool>(
    context: context,
    builder: (_) => BlocProvider(
      create: (_) => sl<BoxTextCubit>(param1: productId, param2: fresh),
      child: BoxTextSheet(productName: productName),
    ),
  );
  if (saved ?? false) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(linked)));
  }
}

/// Pops true once saved. With warnings from the server it stays open to
/// show them.
class BoxTextSheet extends StatelessWidget {
  const new({required this.productName, super.key});

  final String productName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<BoxTextCubit>();
    void close({bool saved = false}) => Navigator.of(context).pop(saved);
    return BlocConsumer<BoxTextCubit, BoxTextState>(
      listener: (_, state) {
        if (state case BoxTextSaved(:final product)
            when product.warnings.isEmpty) {
          close(saved: true);
        }
      },
      builder: (context, state) => switch (state) {
        BoxTextSaved(:final product) => AppBottomSheet(
          title: l10n.boxTextLinked,
          actions: [
            AppButton(label: l10n.done, expand: true, onPressed: close),
          ],
          child: ServerWarnings(warnings: product.warnings),
        ),
        final BoxTextEditing s when s.full => AppBottomSheet(
          title: l10n.boxTextFullTitle,
          actions: [
            AppButton(
              label: l10n.boxTextReplace,
              expand: true,
              isLoading: s.saving,
              onPressed: s.canSave ? () => unawaited(cubit.save()) : null,
            ),
            AppButton(
              label: l10n.back,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: s.saving ? null : cubit.back,
            ),
          ],
          child: _Removals(state: s),
        ),
        final BoxTextEditing s => AppBottomSheet(
          title: l10n.boxTextTitle,
          actions: [
            AppButton(
              label: l10n.boxTextLink,
              expand: true,
              isLoading: s.saving,
              onPressed: s.canSave ? () => unawaited(cubit.save()) : null,
            ),
            AppButton(
              label: l10n.boxTextLater,
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: s.saving ? null : close,
            ),
          ],
          child: _Lines(state: s, productName: productName),
        ),
      },
    );
  }
}

/// The lines of the photo: a checkbox and the text, which can be corrected.
class _Lines extends StatelessWidget {
  const new({required this.state, required this.productName});

  final BoxTextEditing state;
  final String productName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typo = context.typo;
    final colors = context.colors;
    final cubit = context.read<BoxTextCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(productName, style: typo.bodyStrong.copyWith(color: colors.ink)),
        const SizedBox(height: KSpacing.s4),
        Text(
          l10n.boxTextHint(RecognitionTexts.max),
          style: typo.label.copyWith(color: colors.muted),
        ),
        const SizedBox(height: KSpacing.s12),
        for (final (i, line) in state.lines.indexed)
          _LineRow(
            // The rows never move, so the index names one.
            key: ValueKey('box-line-$i'),
            number: i + 1,
            line: line,
            enabled: !state.saving,
            onToggle: line.chosen || state.canTickMore
                ? () => cubit.toggle(i)
                : null,
            onEdit: (text) => cubit.edit(i, text),
          ),
        _Failure(error: state.error),
      ],
    );
  }
}

class _LineRow extends StatefulWidget {
  const new({
    required this.number,
    required this.line,
    required this.enabled,
    required this.onToggle,
    required this.onEdit,
    super.key,
  });

  final int number;
  final BoxLine line;
  final bool enabled;

  /// Null when no more lines can be ticked.
  final VoidCallback? onToggle;
  final ValueChanged<String> onEdit;

  @override
  State<_LineRow> createState() => _LineRowState();
}

class _LineRowState extends State<_LineRow> {
  late final _text = TextEditingController(text: widget.line.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
    child: Row(
      children: [
        Checkbox(
          value: widget.line.chosen,
          semanticLabel: widget.line.text,
          onChanged: widget.enabled && widget.onToggle != null
              ? (_) => widget.onToggle!()
              : null,
        ),
        const SizedBox(width: KSpacing.s4),
        Expanded(
          child: AppTextField(
            label: context.l10n.boxTextLine(widget.number),
            showLabel: false,
            controller: _text,
            ltr: true,
            inputFormatters: [
              LengthLimitingTextInputFormatter(RecognitionTexts.maxLength),
            ],
            enabled: widget.enabled,
            onChanged: widget.onEdit,
          ),
        ),
      ],
    ),
  );
}

/// The product is full: which of its texts make room.
class _Removals extends StatelessWidget {
  const new({required this.state});

  final BoxTextEditing state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typo = context.typo;
    final colors = context.colors;
    final cubit = context.read<BoxTextCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.boxTextFullHint(RecognitionTexts.max),
          style: typo.body.copyWith(color: colors.ink),
        ),
        const SizedBox(height: KSpacing.s4),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.boxTextToRemove(state.toRemove),
            style: typo.label.copyWith(color: colors.muted),
          ),
        ),
        const SizedBox(height: KSpacing.s8),
        for (final text in state.current)
          // The tile's ink needs a Material above the sheet's colour.
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: state.removing.contains(text),
              onChanged: state.saving ? null : (_) => cubit.toggleRemoval(text),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsetsDirectional.zero,
              title: Text(
                text,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.end,
                style: typo.body.copyWith(color: colors.ink),
              ),
            ),
          ),
        _Failure(error: state.error),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const new({required this.error});

  final ApiError? error;

  @override
  Widget build(BuildContext context) => switch (error) {
    null => const SizedBox.shrink(),
    final error => Padding(
      padding: const EdgeInsetsDirectional.only(top: KSpacing.s8),
      child: error.type == ApiErrorType.network
          ? const StatusBanner.offline()
          : StatusBanner(
              message: switch (RecognitionTexts.errorIn(error.fieldErrors)) {
                final text? => context.l10n.fieldError(text),
                null => context.l10n.errorMessage(error),
              },
            ),
    ),
  };
}
