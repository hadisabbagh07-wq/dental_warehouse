import 'package:dental_warehouse/core/components/unit_picker_sheet.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';

/// Switching [line] to another unit of [product]: the pieces it already
/// holds go back to stock first, and it keeps its price name.
UnitChoice unitChoiceOfLine(ProductModel product, InvoiceItemModel line) =>
    UnitChoice(
      name: product.name,
      units: product.units,
      labels: line.priceLabels,
      available:
          product.stockQuantity +
          (line.baseQuantity ?? line.quantity * line.unitFactor),
      breakdown: product.stockBreakdown,
      quantity: line.quantity,
      tier: line.priceTier,
      selected: line.productUnitId,
      switching: true,
    );
