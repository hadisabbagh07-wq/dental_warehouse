import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_type_badge_widget.dart';
import 'package:material_ui/material_ui.dart';

/// One customer in the list: name, type, phone (left to right) and the
/// clinic or university. The whole row opens the details.
class CustomerRowWidget extends StatelessWidget {
  const new({required this.customer, required this.onTap, super.key});

  final CustomerModel customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final organization = customer.organization;
    return Semantics(
      button: true,
      label: [
        customer.name,
        context.l10n.customerType(customer.type),
        customer.phone,
        ?organization,
      ].join('، '),
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(color: colors.border),
        ),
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
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              customer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typo.bodyStrong.copyWith(
                                color: colors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: KSpacing.s8),
                          CustomerTypeBadgeWidget(type: customer.type),
                        ],
                      ),
                      const SizedBox(height: KSpacing.s4),
                      Text(
                        customer.phone,
                        textDirection: TextDirection.ltr,
                        style: typo.label.copyWith(
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (organization != null) ...[
                        const SizedBox(height: KSpacing.s4),
                        Text(
                          organization,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: typo.label.copyWith(color: colors.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder rows with the shape of [CustomerRowWidget], announced once
/// as loading.
class CustomerRowsSkeletonWidget extends StatelessWidget {
  const new({this.count = 6, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: context.l10n.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(height: KSpacing.s8),
              Container(
                padding: const EdgeInsetsDirectional.all(KSpacing.s12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: KRadii.cardAll,
                  border: Border.all(color: colors.border),
                ),
                child: const Column(
                  children: [
                    SkeletonLine(widthFactor: 0.6),
                    SizedBox(height: KSpacing.s12),
                    SkeletonLine(widthFactor: 0.35),
                    SizedBox(height: KSpacing.s12),
                    SkeletonLine(widthFactor: 0.5),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
