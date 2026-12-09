import 'package:dental_warehouse/core/data/models/customer_page_model.dart';
import 'package:dental_warehouse/core/data/models/page_meta_model.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/customers/data/models/customer_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_list_response_model.freezed.dart';
part 'customer_list_response_model.g.dart';

/// Response of `GET /customers`: `{ "data": [customer], "meta": {...} }`.
@freezed
abstract class CustomerListResponseModel with _$CustomerListResponseModel {
  const factory({
    required List<CustomerResponseModel> data,
    required PageMetaModel meta,
  }) = _CustomerListResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$CustomerListResponseModelFromJson(json);

  /// Throws [InvalidDataException] for a bad page or customer.
  CustomerPageModel toPage() {
    if (meta.currentPage < 1) {
      throw const InvalidDataException('current_page must be >= 1');
    }
    return CustomerPageModel(
      customers: [for (final c in data) c.toCustomer()],
      page: meta.currentPage,
      hasMore: meta.currentPage < meta.lastPage,
    );
  }
}
