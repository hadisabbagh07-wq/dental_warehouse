import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the fake waits its latency so loading states show', () async {
    final repo = FakeAuthRepo(
      tokens: InMemoryTokenService(),
      latency: const Duration(milliseconds: 300),
    );
    final watch = Stopwatch()..start();
    final result = await repo.login(
      Credentials.validate(
        email: DemoAccounts.adminEmail,
        password: DemoAccounts.adminPassword,
      ).valueOrNull!,
    );
    expect(result.isSuccess, isTrue);
    expect(
      watch.elapsed,
      greaterThanOrEqualTo(const Duration(milliseconds: 300)),
    );
  });

  test('demo accounts pass local validation', () {
    for (final (email, password) in [
      (DemoAccounts.workerEmail, DemoAccounts.workerPassword),
      (DemoAccounts.adminEmail, DemoAccounts.adminPassword),
    ]) {
      expect(
        Credentials.validate(email: email, password: password)
            is Valid<Credentials>,
        isTrue,
      );
    }
  });
}
