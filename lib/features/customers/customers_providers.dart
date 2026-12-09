import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/customers/data/api_customer_repository.dart';
import 'package:dental_warehouse/features/customers/data/fake_customer_repository.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/add_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/delete_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/edit_customer.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/search_customers.dart';
import 'package:dental_warehouse/features/customers/domain/use_cases/set_credit_limit.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'customers_providers.g.dart';

/// The one place that picks the fake or API implementation.
@Riverpod(keepAlive: true)
CustomerRepository customerRepository(Ref ref) {
  if (ref.watch(appConfigProvider).useFakeData) {
    // Riverpod bridge until PR 13 moves customers to get_it.
    final session = sl<AuthRepo>();
    return FakeCustomerRepository(
      // The fake plays the server: it checks the stored session's
      // permissions, as Laravel would from the token.
      permissions: () async =>
          (await session.currentUser()).dataOrNull?.permissions ?? const {},
    );
  }
  return ApiCustomerRepository(ref.watch(dioProvider));
}

@riverpod
SearchCustomers searchCustomers(Ref ref) =>
    SearchCustomers(ref.watch(customerRepositoryProvider));

@riverpod
AddCustomer addCustomer(Ref ref) =>
    AddCustomer(ref.watch(customerRepositoryProvider));

@riverpod
EditCustomer editCustomer(Ref ref) =>
    EditCustomer(ref.watch(customerRepositoryProvider));

@riverpod
SetCreditLimit setCreditLimit(Ref ref) =>
    SetCreditLimit(ref.watch(customerRepositoryProvider));

@riverpod
DeleteCustomer deleteCustomer(Ref ref) =>
    DeleteCustomer(ref.watch(customerRepositoryProvider));
