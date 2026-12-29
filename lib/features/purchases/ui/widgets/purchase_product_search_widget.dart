import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_product_search/purchase_product_search_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Finds products to add to the purchase (`/products/search`: name,
/// product code, barcode). Tapping a result adds it as a line. A code the
/// search does not know can still be added by barcode; the server then
/// looks it up (`404` names the line).
class PurchaseProductSearchWidget extends StatefulWidget {
  const new({required this.enabled, super.key});

  final bool enabled;

  @override
  State<PurchaseProductSearchWidget> createState() => _SearchState();
}

class _SearchState extends State<PurchaseProductSearchWidget> {
  final _text = TextEditingController();

  /// Codes typed to be added by barcode: digits, at least 6.
  static final _barcode = RegExp(r'^[0-9]{6,}$');

  static const _maxHits = 5;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    _text.clear();
    context.read<PurchaseProductSearchCubit>().clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final form = context.read<PurchaseFormCubit>();
    final search = context.read<PurchaseProductSearchCubit>();
    final state = context.watch<PurchaseProductSearchCubit>().state;
    final muted = typo.label.copyWith(color: colors.muted);

    Widget byBarcode(String query) => _barcode.hasMatch(query)
        ? Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.purchaseAddByBarcode(query),
              icon: Icons.qr_code_rounded,
              variant: AppButtonVariant.secondary,
              onPressed: widget.enabled
                  ? () {
                      form.addBarcode(query);
                      _done();
                    }
                  : null,
            ),
          )
        : const SizedBox.shrink();

    final below = switch (state) {
      PurchaseSearchIdle() => null,
      PurchaseSearchSearching() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s12),
        child: Center(child: CircularProgressIndicator()),
      ),
      PurchaseSearchResults(:final hits) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final hit in hits.take(_maxHits))
            _HitRow(
              hit: hit,
              onTap: widget.enabled
                  ? () {
                      form.addProduct(hit);
                      _done();
                    }
                  : null,
            ),
        ],
      ),
      PurchaseSearchEmpty(:final query) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.purchaseSearchNoResults, style: muted),
          const SizedBox(height: KSpacing.s8),
          byBarcode(query),
        ],
      ),
      PurchaseSearchFailure(:final query) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.purchaseSearchError, style: muted),
          const SizedBox(height: KSpacing.s8),
          Wrap(
            spacing: KSpacing.s8,
            runSpacing: KSpacing.s8,
            children: [
              AppButton(
                label: l10n.retry,
                icon: Icons.refresh_rounded,
                variant: AppButtonVariant.ghost,
                onPressed: () => unawaited(search.retry()),
              ),
              byBarcode(query),
            ],
          ),
        ],
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSearchField(
          controller: _text,
          hintText: l10n.purchaseProductSearchHint,
          enabled: widget.enabled,
          scanEnabled: false,
          onChanged: search.textChanged,
        ),
        if (below != null) ...[const SizedBox(height: KSpacing.s8), below],
      ],
    );
  }
}

class _HitRow extends StatelessWidget {
  const new({required this.hit, required this.onTap});

  final ProductHit hit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final stock = l10n.purchaseLineStockNow(
      l10n.stockParts(hit.stockBreakdown) ?? '${hit.stockQuantity}',
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
      child: Semantics(
        button: true,
        label: '${hit.name}، ${hit.productCode}، $stock',
        excludeSemantics: true,
        child: Material(
          color: colors.surfaceAlt,
          shape: const RoundedRectangleBorder(borderRadius: KRadii.cardAll),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(KSpacing.s12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hit.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: typo.bodyStrong.copyWith(color: colors.ink),
                        ),
                        const SizedBox(height: KSpacing.s4),
                        Text(
                          '${hit.productCode} · $stock',
                          style: typo.label.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Icon(Icons.add_circle_outline_rounded, color: colors.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
