import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/requests/login_request.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/web_services/auth_web_services.dart';

/// [AuthRepo] over the Laravel endpoints in docs/api_contract.md.
final class AuthRepoImpl implements AuthRepo {
  new(this._api, this._tokens);

  final AuthWebServices _api;
  final TokenService _tokens;

  @override
  Future<ApiResult<AppUserModel>> login(Credentials credentials) async {
    final result = await apiCall(
      () => _api.login(LoginRequest.fromCredentials(credentials)),
    );
    switch (result) {
      case Failure(:final error):
        return Failure(error);
      case Success(data: final response):
        final parsed = await ErrorHandler.guard(() async {
          if (response.token.isEmpty) {
            throw const InvalidDataException('empty token');
          }
          // Parse the user before storing the token, so a bad payload never
          // leaves a half-open session behind.
          return response.user.toAppUser();
        });
        final user = parsed.dataOrNull;
        if (user == null) return Failure(parsed.errorOrNull!);
        if (!user.role.usesApp) {
          // A super_admin uses the dashboard only: revoke the new token at
          // once (best effort) and store nothing (ADR-0005).
          await ErrorHandler.guard(
            () => _api.revoke('Bearer ${response.token}'),
          );
          return const Failure(AuthRepo.dashboardOnlyError);
        }
        await _tokens.write(response.token);
        return Success(user);
    }
  }

  @override
  Future<ApiResult<void>> logout() async {
    if (await _tokens.read() != null) {
      // Best effort: the local session ends even if the server is away.
      await ErrorHandler.guard(_api.logout);
    }
    await _tokens.clear();
    return const Success(null);
  }

  @override
  Future<ApiResult<AppUserModel?>> currentUser() async {
    if (await _tokens.read() == null) return const Success(null);
    final result = await apiCall(_api.me);
    switch (result) {
      case Failure(:final error) when error.type == ApiErrorType.unauthorized:
        await _tokens.clear();
        return const Success(null);
      case Failure(:final error):
        if (error.code == ApiCodes.accountDisabled) await _tokens.clear();
        return Failure(error);
      case Success(:final data):
        final user = await ErrorHandler.guard(() async => data.toAppUser());
        if (user.dataOrNull case final u? when !u.role.usesApp) {
          await logout();
          return const Success(null);
        }
        return user;
    }
  }
}
