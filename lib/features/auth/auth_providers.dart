import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/features/auth/data/api_auth_repository.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/restore_session.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/sign_in.dart';
import 'package:dental_warehouse/features/auth/domain/use_cases/sign_out.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_providers.g.dart';

/// The one place that picks the fake or API implementation.
@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  final tokens = ref.watch(tokenStoreProvider);
  if (ref.watch(appConfigProvider).useFakeData) {
    return FakeAuthRepository(tokens: tokens);
  }
  return ApiAuthRepository(dio: ref.watch(dioProvider), tokens: tokens);
}

@Riverpod(keepAlive: true)
Authenticator authenticator(Ref ref) => ref.watch(authRepositoryProvider);

@Riverpod(keepAlive: true)
SessionReader sessionReader(Ref ref) => ref.watch(authRepositoryProvider);

@riverpod
SignIn signIn(Ref ref) => SignIn(ref.watch(authenticatorProvider));

@Riverpod(keepAlive: true)
SignOut signOut(Ref ref) => SignOut(ref.watch(authenticatorProvider));

@Riverpod(keepAlive: true)
RestoreSession restoreSession(Ref ref) =>
    RestoreSession(ref.watch(sessionReaderProvider));
