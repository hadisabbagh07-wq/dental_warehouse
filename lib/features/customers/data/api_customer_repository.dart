import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/features/customers/data/dto/customer_dto.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';
import 'package:dio/dio.dart';

/// Talks to the customer endpoints in docs/api_contract.md.
final class ApiCustomerRepository implements CustomerRepository {
  new(this._dio);

  final Dio _dio;

  static Customer _customerFrom(Response<Map<String, Object?>> response) =>
      CustomerDto.fromJson(response.data!['data']! as Map<String, Object?>)
          .toDomain();

  @override
  Future<Result<CustomerPage>> list({String query = '', int page = 1}) {
    return runApiCall(() async {
      final response = await _dio.get<Map<String, Object?>>(
        '/customers',
        queryParameters: {if (query.isNotEmpty) 'q': query, 'page': page},
      );
      final body = response.data!;
      final meta = body['meta']! as Map<String, Object?>;
      final current = meta['current_page']! as int;
      final last = meta['last_page']! as int;
      return CustomerPage(
        customers: [
          for (final item in body['data']! as List<Object?>)
            CustomerDto.fromJson(item! as Map<String, Object?>).toDomain(),
        ],
        page: current,
        hasMore: current < last,
      );
    });
  }

  @override
  Future<Result<Customer>> get(CustomerId id) => runApiCall(
    () async => _customerFrom(
      await _dio.get<Map<String, Object?>>('/customers/${id.value}'),
    ),
  );

  @override
  Future<Result<Customer>> create(CustomerDraft draft) => runApiCall(
    () async => _customerFrom(
      await _dio.post<Map<String, Object?>>(
        '/customers',
        data: customerDraftToJson(draft),
      ),
    ),
  );

  @override
  Future<Result<Customer>> update(CustomerId id, CustomerDraft draft) =>
      runApiCall(
        () async => _customerFrom(
          await _dio.patch<Map<String, Object?>>(
            '/customers/${id.value}',
            data: customerDraftToJson(draft),
          ),
        ),
      );

  @override
  Future<Result<Customer>> setCreditLimit(CustomerId id, CreditLimit limit) =>
      runApiCall(
        () async => _customerFrom(
          await _dio.patch<Map<String, Object?>>(
            '/customers/${id.value}/credit-limit',
            data: CreditLimitDto.fromDomain(limit).toJson(),
          ),
        ),
      );

  @override
  Future<Result<void>> delete(CustomerId id) =>
      runApiCall(() => _dio.delete<void>('/customers/${id.value}'));
}
