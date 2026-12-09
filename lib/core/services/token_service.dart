import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the Sanctum token lives. The only secret the app stores.
abstract interface class TokenService {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Production store, backed by Keychain / Android Keystore.
final class SecureTokenService implements TokenService {
  new([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'auth_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// For fake-data runs and tests.
final class InMemoryTokenService implements TokenService {
  new([this._token]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
