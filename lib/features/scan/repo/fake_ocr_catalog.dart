import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';

/// The fake catalog (`USE_FAKE_DATA`).
final class FakeOcrCatalog implements OcrCatalogSource {
  const new();

  @override
  Future<List<OcrCatalogEntry>> entries() async {
    return [
      for (final p in fakeCatalog)
        if (p.isActive) ocrEntryOf(p),
    ];
  }
}
