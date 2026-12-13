import 'dart:io';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/fake_repos.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/features/auth/data/models/demo_logins_model.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo_impl.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo_impl.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart'
    as sales;
import 'package:dental_warehouse/features/invoices/repo/sales_repo_impl.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo_impl.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('di_test'));
  tearDown(() async {
    await sl.reset();
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  AppConfig config({required bool fake}) => AppConfig.resolve(
    flavor: Flavor.dev,
    apiBaseUrl: fake ? '' : 'https://api.example.com/api',
    useFakeData: fake,
  );

  test('registers config, cache, token, session, Dio and ThemeCubit', () async {
    final cfg = config(fake: true);
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: cfg,
      cacheDirectory: dir.path,
      isOnline: () async => true,
    );
    expect(sl<AppConfig>(), same(cfg));
    expect(Statics.config, same(cfg));
    expect(sl<CachingServices>(), isNotNull);
    expect(sl<SessionExpiry>(), same(sl<SessionExpiry>()));
    expect(sl<Dio>(), same(sl<Dio>()));
    expect(sl<ThemeCubit>(), same(Statics.themeCubit));
    expect(
      sl<Dio>().interceptors,
      containsAllInOrder([isA<AppInterceptor>(), isA<RetryInterceptor>()]),
    );
  });

  test(
    'fake data keeps the token in memory; real data uses secure storage',
    () async {
      await setupDI(
        registerFakeRepos: registerFakeRepos,
        config: config(fake: true),
        cacheDirectory: dir.path,
      );
      expect(sl<TokenService>(), isA<InMemoryTokenService>());
      await sl.reset();
      await Hive.close();

      await setupDI(
        registerFakeRepos: registerFakeRepos,
        config: config(fake: false),
        cacheDirectory: dir.path,
      );
      expect(sl<TokenService>(), isA<SecureTokenService>());
    },
  );

  test('fake data needs the dev-only registrar (prod passes none)', () async {
    await expectLater(
      setupDI(config: config(fake: true), cacheDirectory: dir.path),
      throwsStateError,
    );
  });

  test('demo logins exist only in a fake-data build', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(Statics.demoLogins, isA<DemoLoginsModel>());
    await sl.reset();
    await Hive.close();

    await setupDI(config: config(fake: false), cacheDirectory: dir.path);
    expect(Statics.demoLogins, isNull);
  });

  test('ThemeCubit starts from the mode saved in Hive', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    await sl<ThemeCubit>().select(ThemeMode.dark);
    expect(sl<CachingServices>().getString(KKeys.themeMode), 'dark');
    await sl.reset();
    await Hive.close();

    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(sl<ThemeCubit>().state, ThemeMode.dark);
  });

  test('Dio uses the isOnline check given to setupDI', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: false),
      cacheDirectory: dir.path,
      isOnline: () async => false,
    );
    // Offline: the interceptor fails fast with a connection error.
    await expectLater(
      sl<Dio>().get<Object?>('/customers'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
  });

  test('customers: one repo behind both interfaces, fake or impl', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(sl<CustomersRepo>(), isA<FakeCustomersRepo>());
    expect(sl<CustomerAdminRepo>(), same(sl<CustomersRepo>()));
    await sl.reset();
    await Hive.close();

    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: false),
      cacheDirectory: dir.path,
    );
    expect(sl<CustomersRepo>(), isA<CustomersRepoImpl>());
    expect(sl<CustomerAdminRepo>(), same(sl<CustomersRepo>()));
  });

  test('catalog and exchange rate: fake or impl', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(sl<ProductsReader>(), isA<FakeProductsRepo>());
    expect(sl<CatalogFiltersRepo>(), same(sl<ProductsReader>()));
    expect(sl<CatalogReader>(), isA<FakeCatalogRepo>());
    expect(sl<ExchangeRateRepo>(), isA<FakeExchangeRateRepo>());
    await sl.reset();
    await Hive.close();

    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: false),
      cacheDirectory: dir.path,
    );
    expect(sl<ProductsReader>(), isA<ProductsRepoImpl>());
    expect(sl<CatalogFiltersRepo>(), same(sl<ProductsReader>()));
    expect(sl<CatalogReader>(), isA<CatalogRepoImpl>());
    expect(sl<ExchangeRateRepo>(), isA<ExchangeRateRepoImpl>());
  });

  test('the fake catalog shows wholesale only to an admin', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    final reader = sl<ProductsReader>();
    Future<Object?> wholesale() async =>
        (await reader.get(const ProductId(1))).dataOrNull?.prices.wholesale;
    expect(await wholesale(), isNull, reason: 'signed out');
    await sl<AuthRepo>().login(
      Credentials.validate(
        email: DemoAccounts.adminEmail,
        password: DemoAccounts.adminPassword,
      ).valueOrNull!,
    );
    expect(await wholesale(), isNotNull);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test(
    'the fake customers repo checks the signed-in user permissions',
    () async {
      await setupDI(
        registerFakeRepos: registerFakeRepos,
        config: config(fake: true),
        cacheDirectory: dir.path,
      );
      final admin = sl<CustomerAdminRepo>();
      expect(
        (await admin.delete(const CustomerId(1))).errorOrNull?.type,
        ApiErrorType.permission,
        reason: 'signed out',
      );

      await sl<AuthRepo>().login(
        Credentials.validate(
          email: DemoAccounts.adminEmail,
          password: DemoAccounts.adminPassword,
        ).valueOrNull!,
      );
      expect((await admin.delete(const CustomerId(1))).isSuccess, isTrue);
    },
    timeout: const Timeout(Duration(seconds: 10)),
  );

  test('invoices: one repo behind both interfaces, fake or impl', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(sl<InvoiceCreator>(), isA<FakeInvoicesRepo>());
    expect(sl<CustomerCreditRepo>(), same(sl<InvoiceCreator>()));
    expect(sl<InvoiceReader>(), same(sl<InvoiceCreator>()));
    expect(sl<ReturnCreator>(), same(sl<InvoiceCreator>()));
    expect(sl<PaymentCorrector>(), same(sl<InvoiceCreator>()));
    expect(sl<InvoiceAuditReader>(), same(sl<InvoiceCreator>()));
    expect(sl<SaleDraftStore>(), same(sl<SaleDraftStore>()));
    expect(sl<sales.SaleDraftRepo>(), isA<FakeSalesRepo>());
    expect(sl<sales.InvoiceReader>(), same(sl<sales.SaleDraftRepo>()));
    expect(sl<sales.ReturnsRepo>(), same(sl<sales.SaleDraftRepo>()));
    expect(sl<sales.DebtsRepo>(), same(sl<sales.SaleDraftRepo>()));
    await sl.reset();
    await Hive.close();

    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: false),
      cacheDirectory: dir.path,
    );
    expect(sl<InvoiceCreator>(), isA<InvoicesRepoImpl>());
    expect(sl<CustomerCreditRepo>(), same(sl<InvoiceCreator>()));
    expect(sl<InvoiceReader>(), same(sl<InvoiceCreator>()));
    expect(sl<ReturnCreator>(), same(sl<InvoiceCreator>()));
    expect(sl<PaymentCorrector>(), same(sl<InvoiceCreator>()));
    expect(sl<InvoiceAuditReader>(), same(sl<InvoiceCreator>()));
    expect(sl<sales.SaleDraftRepo>(), isA<SalesRepoImpl>());
    expect(sl<sales.InvoiceReader>(), same(sl<sales.SaleDraftRepo>()));
    expect(sl<sales.ReturnsRepo>(), same(sl<sales.SaleDraftRepo>()));
    expect(sl<sales.DebtsRepo>(), same(sl<sales.SaleDraftRepo>()));
  });

  test('scan: recognition repo is the fake or the Retrofit one', () async {
    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: true),
      cacheDirectory: dir.path,
    );
    expect(sl<RecognitionRepo>(), isA<FakeRecognitionRepo>());
    await sl.reset();
    await Hive.close();

    await setupDI(
      registerFakeRepos: registerFakeRepos,
      config: config(fake: false),
      cacheDirectory: dir.path,
    );
    expect(sl<RecognitionRepo>(), isA<RecognitionRepoImpl>());
  });

  test(
    'a fake sale lowers the stock the fake catalog shows and names the seller',
    () async {
      await setupDI(
        registerFakeRepos: registerFakeRepos,
        config: config(fake: true),
        cacheDirectory: dir.path,
      );
      await sl<AuthRepo>().login(
        Credentials.validate(
          email: DemoAccounts.workerEmail,
          password: DemoAccounts.workerPassword,
        ).valueOrNull!,
      );
      await sl<SessionCubit>().restore();
      Future<int> stock() async =>
          (await sl<ProductsReader>().get(const ProductId(1)))
              .dataOrNull!
              .stockQuantity;
      final before = await stock();
      final rate = ExchangeRate(13000);
      final saved = await sl<InvoiceCreator>().createSale(
        NewSaleModel(
          currency: Currency.syp,
          tier: PriceTier.retail,
          rate: rate,
          payment: const PaymentPlan.cash(),
          lines: [
            NewSaleLineModel(
              productId: const ProductId(1),
              quantity: 2,
              unitPrice: rate.toSyp(const Money.usdCents(4500)),
              basePrice: rate.toSyp(const Money.usdCents(4500)),
            ),
          ],
        ),
        idempotencyKey: 'di-test',
      );
      expect(saved.dataOrNull?.createdByName, isNotEmpty);
      expect(await stock(), before - 2);
    },
    timeout: const Timeout(Duration(seconds: 10)),
  );
}
