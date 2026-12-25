import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/models/demo_logins_model.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:meta/meta.dart';

/// A demo account the fake backend accepts.
@immutable
final class FakeAccount {
  const new({required this.password, required this.user});

  final String password;
  final AppUserModel user;
}

/// The demo accounts shown on the login screen in dev builds.
abstract final class DemoAccounts {
  static const workerEmail = 'worker@demo.local';
  static const workerPassword = 'Worker123!';
  static const adminEmail = 'admin@demo.local';
  static const adminPassword = 'Admin123!';

  /// A dashboard-only account: the app refuses it (ADR-0005).
  static const superAdminEmail = 'super@demo.local';
  static const superAdminPassword = 'Super123!';

  /// What the dev login screen shows (registered by `fake_repos.dart`).
  static const logins = DemoLoginsModel(
    worker: (email: workerEmail, password: workerPassword),
    admin: (email: adminEmail, password: adminPassword),
  );

  static final List<FakeAccount> all = [
    FakeAccount(
      password: workerPassword,
      user: AppUserModel(
        id: const UserId(1),
        name: 'سامر الخطيب',
        email: workerEmail,
        role: Role.worker,
        permissions: defaultPermissionsFor(Role.worker),
      ),
    ),
    FakeAccount(
      password: adminPassword,
      user: AppUserModel(
        id: const UserId(2),
        name: 'رامي الحلبي',
        email: adminEmail,
        role: Role.admin,
        permissions: defaultPermissionsFor(Role.admin),
      ),
    ),
    FakeAccount(
      password: superAdminPassword,
      user: AppUserModel(
        id: const UserId(3),
        name: 'Super Admin',
        email: superAdminEmail,
        role: Role.superAdmin,
        permissions: defaultPermissionsFor(Role.superAdmin),
      ),
    ),
  ];
}

/// In-memory backend with the same contract as `AuthRepoImpl` (shared
/// contract tests), including its errors.
final class FakeAuthRepo implements AuthRepo {
  new({
    required this._tokens,
    List<FakeAccount>? accounts,
    this.latency = const Duration(milliseconds: 600),
  }) : _accounts = accounts ?? DemoAccounts.all;

  /// The message Laravel sends for wrong credentials (401,
  /// `invalid_credentials`).
  static const wrongCredentialsMessage = 'بيانات الدخول غير صحيحة.';

  /// The message Laravel sends for a stopped account (403,
  /// `account_disabled`).
  static const accountDisabledMessage = 'هذا الحساب موقوف، راجع المدير.';

  static const _accountDisabled = ApiError(
    ApiErrorType.permission,
    statusCode: 403,
    message: accountDisabledMessage,
    code: ApiCodes.accountDisabled,
  );

  final TokenService _tokens;
  final List<FakeAccount> _accounts;

  /// Simulated network delay, so loading states are visible.
  final Duration latency;

  /// When true every server call fails with [ApiErrorType.network].
  bool offline = false;

  /// Emails of the accounts the dashboard stopped.
  final Set<String> disabled = {};

  Future<ApiError?> _network() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return offline ? const ApiError(ApiErrorType.network) : null;
  }

  static String _tokenFor(AppUserModel user) => 'fake-token-${user.id.value}';

  @override
  Future<ApiResult<AppUserModel>> login(Credentials credentials) async {
    if (await _network() case final error?) return Failure(error);
    final account = _accounts
        .where(
          (a) =>
              a.user.email == credentials.email &&
              a.password == credentials.password,
        )
        .firstOrNull;
    if (account == null) {
      return const Failure(
        ApiError(
          ApiErrorType.unauthorized,
          statusCode: 401,
          message: wrongCredentialsMessage,
          code: ApiCodes.invalidCredentials,
        ),
      );
    }
    if (disabled.contains(account.user.email)) {
      return const Failure(_accountDisabled);
    }
    if (!account.user.role.usesApp) {
      return const Failure(AuthRepo.dashboardOnlyError);
    }
    await _tokens.write(_tokenFor(account.user));
    return Success(account.user);
  }

  @override
  Future<ApiResult<void>> logout() async {
    await _network();
    await _tokens.clear();
    return const Success(null);
  }

  @override
  Future<ApiResult<AppUserModel?>> currentUser() async {
    final token = await _tokens.read();
    if (token == null) return const Success(null);
    if (await _network() case final error?) return Failure(error);
    final user = _accounts
        .map((a) => a.user)
        .where((u) => _tokenFor(u) == token)
        .firstOrNull;
    if (user == null) await _tokens.clear();
    if (disabled.contains(user?.email)) {
      await _tokens.clear();
      return const Failure(_accountDisabled);
    }
    return Success(user);
  }
}
