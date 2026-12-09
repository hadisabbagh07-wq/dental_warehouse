/// How much of a product is left, for badges and the stock filter.
enum StockStatus { inStock, low, out }

/// Out at 0 or below; low at or below [lowThreshold]; otherwise in stock.
/// A threshold of 0 means the product is never "low".
StockStatus stockStatusOf({required int quantity, required int lowThreshold}) {
  if (quantity <= 0) return StockStatus.out;
  if (quantity <= lowThreshold) return StockStatus.low;
  return StockStatus.inStock;
}
