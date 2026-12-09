import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements FlutterSecureStorage;

void main() {
  test('InMemoryTokenService reads, writes and clears', () async {
    final store = InMemoryTokenService();
    expect(await store.read(), isNull);
    await store.write('t');
    expect(await store.read(), 't');
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('SecureTokenService uses one key in secure storage', () async {
    final storage = _MockStorage();
    when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => 't');
    when(() => storage.write(key: 'auth_token', value: 'n'))
        .thenAnswer((_) async {});
    when(() => storage.delete(key: 'auth_token')).thenAnswer((_) async {});

    final store = SecureTokenService(storage);
    expect(await store.read(), 't');
    await store.write('n');
    await store.clear();

    verify(() => storage.write(key: 'auth_token', value: 'n')).called(1);
    verify(() => storage.delete(key: 'auth_token')).called(1);
  });

  test('SecureTokenService defaults to the platform storage', () {
    expect(SecureTokenService.new, returnsNormally);
  });
}
