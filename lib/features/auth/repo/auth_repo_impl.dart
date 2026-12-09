import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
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
  Future<ApiResult<AppUserModel>> login(Credentials credentials) {
    return ErrorHandler.guard(() async {
      final response = await _api.login(
        LoginRequest.fromCredentials(credentials),
      );
      if (response.token.isEmpty) {
        throw const InvalidDataException('empty token');
      }
      // Parse the user before storing the token, so a bad payload never
      // leaves a half-open session behind.
      final user = response.user.toAppUser();
      await _tokens.write(response.token);
      return user;
    });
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
    final result = await ErrorHandler.guard<AppUserModel?>(
      () async => (await _api.me()).data.toAppUser(),
    );
    if (result.errorOrNull?.type == ApiErrorType.unauthorized) {
      await _tokens.clear();
      return const Success(null);
    }
    return result;
  }
}
