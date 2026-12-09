import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/dto/user_dto.dart';
import 'package:dental_warehouse/features/auth/domain/app_user.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:dio/dio.dart';

/// Talks to the Laravel endpoints in docs/api_contract.md.
final class ApiAuthRepository implements AuthRepository {
  new({
    required this._dio,
    required this._tokens,
    this.deviceName = defaultDeviceName,
  });

  /// Sanctum labels each token with the device that created it.
  static const defaultDeviceName = 'dental_warehouse_mobile';

  final Dio _dio;
  final TokenService _tokens;
  final String deviceName;

  @override
  Future<Result<AppUser>> signIn(Credentials credentials) {
    return runApiCall(() async {
      final response = await _dio.post<Map<String, Object?>>(
        '/auth/login',
        data: {
          'email': credentials.email,
          'password': credentials.password,
          'device_name': deviceName,
        },
      );
      final dto = LoginResponseDto.fromJson(response.data!);
      if (dto.token.isEmpty) {
        throw const DtoValidationException('empty token');
      }
      // Parse the user before storing the token, so a bad payload never
      // leaves a half-open session behind.
      final user = dto.user.toDomain();
      await _tokens.write(dto.token);
      return user;
    });
  }

  @override
  Future<Result<void>> signOut() async {
    if (await _tokens.read() != null) {
      // Best effort: the local session ends even if the server is away.
      await runApiCall(() => _dio.post<void>('/auth/logout'));
    }
    await _tokens.clear();
    return const Success(null);
  }

  @override
  Future<Result<AppUser?>> currentUser() async {
    if (await _tokens.read() == null) return const Success(null);
    final result = await runApiCall(() async {
      final response = await _dio.get<Map<String, Object?>>('/auth/me');
      final data = response.data!['data']! as Map<String, Object?>;
      return UserDto.fromJson(data).toDomain();
    });
    if (result case Err(failure: UnauthorizedFailure())) {
      await _tokens.clear();
      return const Success(null);
    }
    return result;
  }
}
