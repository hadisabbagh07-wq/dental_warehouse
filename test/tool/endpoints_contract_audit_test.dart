import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/endpoints_contract_audit.dart';

const _source = '''
abstract final class EndPoints {
  static const host = String.fromEnvironment('API_BASE_URL');
  static const login = '/auth/login';
  static const invoiceItem = '/invoices/{id}/items/{item}';
  static const byNumber = '/invoices/number/{number}';
}
''';

void main() {
  test('reads only the path constants', () {
    expect(endPointPaths(_source), {
      'login': '/auth/login',
      'invoiceItem': '/invoices/{id}/items/{item}',
      'byNumber': '/invoices/number/{number}',
    });
  });

  test('placeholder names may differ', () {
    expect(
      normalizePath('/invoices/{id}/items/{item}'),
      '/invoices/{}/items/{}',
    );
    const doc = '''
| POST | `/auth/login` | x |
| DELETE | `/invoices/{invoice}/items/{item_id}` | x |
| GET | `/invoices/number/{invoice_number}` | x |
''';
    expect(missingFromContract(_source, doc), isEmpty);
  });

  test('a path missing from the doc is reported by name', () {
    const doc = '| POST | `/auth/login` | x |';
    expect(missingFromContract(_source, doc), [
      'byNumber (/invoices/number/{number})',
      'invoiceItem (/invoices/{id}/items/{item})',
    ]);
  });

  test('a longer documented path does not count as the shorter one', () {
    const doc = '`/auth/login/extra`';
    expect(missingFromContract("static const login = '/auth/login';", doc), [
      'login (/auth/login)',
    ]);
  });

  test('the real EndPoints are all in docs/api_contract.md', () {
    final source = File('lib/core/constants/server/end_points.dart')
        .readAsStringSync();
    final contract = File('docs/api_contract.md').readAsStringSync();
    expect(endPointPaths(source), isNotEmpty);
    expect(missingFromContract(source, contract), isEmpty);
  });
}
