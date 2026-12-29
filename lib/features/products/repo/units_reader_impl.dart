import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';

final class UnitsReaderImpl implements UnitsReader {
  const new(this._api);

  final CatalogWebServices _api;

  @override
  Future<ApiResult<List<UnitModel>>> units() async =>
      switch (await apiCall(_api.units)) {
        Success(:final data) => Success([
          for (final unit in data)
            if (unit.isActive) unit,
        ]),
        Failure(:final error) => Failure(error),
      };
}
