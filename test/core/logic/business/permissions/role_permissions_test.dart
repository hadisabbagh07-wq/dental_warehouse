import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('defaultPermissionsFor', () {
    test('a worker sells, cancels their own draft, lists/adds customers and '
        'connects the printer, nothing else', () {
      expect(defaultPermissionsFor(Role.worker), {
        Permission.createSalesInvoice,
        Permission.cancelDraft,
        Permission.manageCustomers,
        Permission.connectPrinter,
      });
    });

    test('an admin has every permission', () {
      expect(defaultPermissionsFor(Role.admin), Permission.values.toSet());
    });

    test('no admin-only action of the role table is given to a worker', () {
      final worker = defaultPermissionsFor(Role.worker);
      for (final p in [
        Permission.editCustomer,
        Permission.deleteCustomer,
        Permission.viewDebts,
        Permission.editPrices,
        Permission.createReturn,
        Permission.recordPayment,
        Permission.changePaymentStatus,
        Permission.addProduct,
        Permission.editProductPhotos,
        Permission.editProductBarcode,
        Permission.editRecognitionTexts,
        Permission.adjustStock,
        Permission.managePurchases,
        Permission.viewAllInvoices,
        Permission.managePrinter,
      ]) {
        expect(worker, isNot(contains(p)), reason: p.name);
      }
    });

    test('every seller connects the printer; only an admin changes its paper '
        'width and cash drawer', () {
      final worker = defaultPermissionsFor(Role.worker);
      final admin = defaultPermissionsFor(Role.admin);
      expect(worker, contains(Permission.connectPrinter));
      expect(admin, contains(Permission.connectPrinter));
      expect(worker, isNot(contains(Permission.managePrinter)));
      expect(admin, contains(Permission.managePrinter));
    });

    test('only an admin changes a barcode or the counted stock', () {
      final worker = defaultPermissionsFor(Role.worker);
      final admin = defaultPermissionsFor(Role.admin);
      for (final p in [Permission.editProductBarcode, Permission.adjustStock]) {
        expect(admin, contains(p));
        expect(worker, isNot(contains(p)));
      }
    });

    test('a super admin gets nothing in the app', () {
      expect(defaultPermissionsFor(Role.superAdmin), isEmpty);
    });

    test('the returned set cannot be modified', () {
      expect(
        () => defaultPermissionsFor(Role.worker).add(Permission.viewDebts),
        throwsUnsupportedError,
      );
    });
  });
}
