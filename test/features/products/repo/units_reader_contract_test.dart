import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:dental_warehouse/features/products/repo/units_reader_impl.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import 'fake_laravel_catalog.dart';

void main() {
  final fake = FakeCatalogRepo(latency: Duration.zero);
  final server = FakeLaravelCatalog();
  for (final (name, UnitsReader reader, void Function() cut) in [
    ('FakeCatalogRepo', fake, () => fake.offline = true),
    (
      'UnitsReaderImpl',
      UnitsReaderImpl(CatalogWebServices(dioFor(server))),
      () => server.offline = true,
    ),
  ]) {
    test('$name contract: the active units, then offline', () async {
      final units = (await reader.units()).dataOrNull!;
      expect(units.first.name, 'قطعة');
      expect(units.map((u) => u.name), isNot(contains('مشط')));
      expect(units.every((u) => u.isActive), isTrue);
      cut();
      expect((await reader.units()).errorOrNull?.type, ApiErrorType.network);
    });
  }
}
