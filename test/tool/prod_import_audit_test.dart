import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/prod_import_audit.dart';

void main() {
  group('real entrypoints', () {
    test('main_prod.dart never reaches the gallery or other dev-only code', () {
      expect(devOnlyReachedFrom('lib/main_prod.dart'), isEmpty);
    });

    test('main_dev.dart does reach the gallery (control case)', () {
      expect(
        devOnlyReachedFrom('lib/main_dev.dart'),
        contains('lib/features/gallery/ui/screens/gallery_screen.dart'),
      );
    });

    test('main_dev.dart reaches the fake repos; main_prod.dart does not', () {
      expect(
        devOnlyReachedFrom('lib/main_dev.dart'),
        containsAll([
          'lib/core/logic/singleton/fake_repos.dart',
          'lib/features/auth/repo/fake_auth_repo.dart',
          'lib/features/products/repo/fake_catalog_repo.dart',
          'lib/features/invoices/repo/fake_sales_repo.dart',
        ]),
      );
    });

    test('the walk follows the whole app, not just the entrypoint', () {
      final reached = reachableFrom('lib/main_prod.dart');
      expect(reached, contains('lib/core/utils/routes/router.dart'));
      expect(reached, contains('lib/core/components/app_button.dart'));
    });
  });

  test('a prod import chain into the gallery is caught', () {
    final root = Directory.systemTemp.createTempSync('prod_audit');
    addTearDown(() => root.deleteSync(recursive: true));
    void write(String path, String body) => File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(body);

    write(
      'lib/main_prod.dart',
      "import 'package:dental_warehouse/core/utils/routes/router.dart';\n",
    );
    write(
      'lib/core/utils/routes/router.dart',
      "import '../../../features/gallery/g.dart';\n",
    );
    write('lib/features/gallery/g.dart', "import 'dart:io';\n");

    expect(devOnlyReachedFrom('lib/main_prod.dart', root: root.path), [
      'lib/features/gallery/g.dart',
    ]);
  });

  test('fake_* files are dev-only wherever they live', () {
    expect(isDevOnly('lib/features/x/repo/fake_x_repo.dart'), isTrue);
    expect(isDevOnly('lib/core/logic/singleton/fake_repos.dart'), isTrue);
    expect(isDevOnly('lib/features/x/repo/x_repo_impl.dart'), isFalse);
    expect(isDevOnly('lib/features/fake_dir/x.dart'), isFalse);
  });
}
