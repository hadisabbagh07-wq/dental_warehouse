import 'package:dental_warehouse/core/error/failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every failure has value equality, hashCode and toString', () {
    final cases = <Failure, Failure>{
      const NetworkFailure(): const NetworkFailure(),
      const NetworkFailure(NetworkFailureKind.timeout): const NetworkFailure(
        NetworkFailureKind.timeout,
      ),
      const UnauthorizedFailure(): const UnauthorizedFailure(),
      const NotFoundFailure(): const NotFoundFailure(),
      const PermissionFailure(): const PermissionFailure(),
      const UnknownFailure('x'): const UnknownFailure('x'),
      const ValidationFailure(
        fieldErrors: {
          'price': ['low'],
        },
        message: 'm',
      ): const ValidationFailure(
        fieldErrors: {
          'price': ['low'],
        },
        message: 'm',
      ),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      expect(key, value);
      expect(key.hashCode, value.hashCode);
      expect(key.toString(), isNotEmpty);
    }
  });

  test('different failures are not equal', () {
    expect(const NetworkFailure(), isNot(const UnauthorizedFailure()));
    expect(
      const NetworkFailure(),
      isNot(const NetworkFailure(NetworkFailureKind.server)),
    );
    expect(const UnknownFailure('a'), isNot(const UnknownFailure('b')));
    expect(
      const ValidationFailure(
        fieldErrors: {
          'a': ['x'],
        },
      ),
      isNot(
        const ValidationFailure(
          fieldErrors: {
            'a': ['y'],
          },
        ),
      ),
    );
    expect(
      const ValidationFailure(
        fieldErrors: {
          'a': ['x'],
        },
      ),
      isNot(
        const ValidationFailure(
          fieldErrors: {
            'b': ['x'],
          },
        ),
      ),
    );
    expect(
      const ValidationFailure(
        fieldErrors: {
          'a': ['x'],
        },
      ),
      isNot(
        const ValidationFailure(
          fieldErrors: {
            'a': ['x', 'y'],
          },
        ),
      ),
    );
    expect(
      const ValidationFailure(),
      isNot(
        const ValidationFailure(
          fieldErrors: {
            'a': ['x'],
          },
        ),
      ),
    );
  });

  test('ValidationFailure.errorsFor returns the field messages or empty', () {
    const failure = ValidationFailure(
      fieldErrors: {
        'price': ['السعر أقل من سعر التكلفة'],
      },
    );
    expect(failure.errorsFor('price'), ['السعر أقل من سعر التكلفة']);
    expect(failure.errorsFor('qty'), isEmpty);
  });
}
