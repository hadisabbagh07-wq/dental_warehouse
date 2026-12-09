import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Valid carries the value', () {
    const Validated<int> v = Valid(3);
    expect(v.valueOrNull, 3);
    expect(v, const Valid(3));
    expect(v.hashCode, const Valid(3).hashCode);
    expect(v, isNot(const Valid(4)));
  });

  test('Invalid carries field errors and compares by value', () {
    const Validated<int> v = Invalid({
      'a': ['x'],
    });
    expect(v.valueOrNull, isNull);
    expect(
      v,
      const Invalid<int>({
        'a': ['x'],
      }),
    );
    expect(
      v.hashCode,
      const Invalid<int>({
        'a': ['x'],
      }).hashCode,
    );
    for (final other in const [
      Invalid<int>({}),
      Invalid<int>({
        'b': ['x'],
      }),
      Invalid<int>({
        'a': ['y'],
      }),
      Invalid<int>({
        'a': ['x', 'y'],
      }),
    ]) {
      expect(v, isNot(other));
    }
    expect(v.toString(), contains('a'));
  });
}
