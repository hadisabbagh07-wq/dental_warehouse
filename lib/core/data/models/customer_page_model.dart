import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer_page_model.freezed.dart';

/// One page of a customer list. Pages start at 1.
@freezed
abstract class CustomerPageModel with _$CustomerPageModel {
  const factory({
    required List<CustomerModel> customers,
    required int page,
    required bool hasMore,
  }) = _CustomerPageModel;
}
