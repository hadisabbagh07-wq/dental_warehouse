import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';

/// The fake catalog (`USE_FAKE_DATA`).
final class FakeOcrCatalog implements OcrCatalogSource {
  const new();

  @override
  Future<List<OcrCatalogEntry>> entries() async {
    final brands = {for (final b in fakeBrands) b.id: b.name};
    return [for (final p in fakeProducts) ocrEntryOf(p, brands[p.brandId])];
  }
}
