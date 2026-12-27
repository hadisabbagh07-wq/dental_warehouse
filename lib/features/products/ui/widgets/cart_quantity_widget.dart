import 'dart:async';

import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The "+" of a catalog card. Once the product is on the open invoice it is
/// a "− quantity +" stepper; "−" at 1 takes the product off.
///
/// "+" is off when the product has no price at all. Out of stock it is grey
/// and a tap says "نفدت الكمية".
/// [enabled] is false while the list comes from the device (offline).
class CartQuantityWidget extends StatelessWidget {
  const new({required this.product, required this.enabled, super.key});

  final ProductModel product;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final (quantity, canEdit, soldOut) = context
        .select<CatalogCartCubit, (int, bool, bool)>(
          (c) => (
            c.state.quantityOf(product.id),
            c.state.canEdit,
            c.state.soldOut.contains(product.id),
          ),
        );
    final editable = enabled && canEdit;
    void change(int value) =>
        unawaited(context.read<CatalogCartCubit>().setQuantity(product, value));
    if (quantity == 0) {
      final out = soldOut || product.stockQuantity <= 0;
      return AddButton(
        soldOut: out,
        onPressed: switch (editable && product.startTier != null) {
          false => null,
          true when out => context.read<CatalogCartCubit>().tellSoldOut,
          true => () => change(1),
        },
      );
    }
    return QuantityStepper(
      value: quantity,
      min: 0,
      max: soldOut ? quantity : null,
      onChanged: editable ? change : null,
    );
  }
}
