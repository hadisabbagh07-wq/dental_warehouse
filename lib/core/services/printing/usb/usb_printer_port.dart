import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:meta/meta.dart';

/// A USB printer: the numbers its maker gave the model, which stay the same
/// every time it is plugged in.
@immutable
final class UsbPrinterId {
  const new({required this.vendorId, required this.productId, this.name});

  final int vendorId;
  final int productId;

  /// What the printer calls itself; null when it says nothing.
  final String? name;

  /// The name does not count: the same printer, plugged in again.
  @override
  bool operator ==(Object other) =>
      other is UsbPrinterId &&
      other.vendorId == vendorId &&
      other.productId == productId;

  @override
  int get hashCode => Object.hash(vendorId, productId);

  @override
  String toString() => 'UsbPrinterId($vendorId:$productId)';
}

/// The phone's USB port, as far as printers go. Behind an interface so
/// tests never touch Android.
abstract interface class UsbPrinterPort {
  /// The printers plugged in now. Empty on a phone without USB host.
  Future<List<UsbPrinterId>> printers();

  /// Something was plugged in or pulled out.
  Stream<void> get changes;

  /// Opens [printer], asking the user for access first when Android needs
  /// it. Throws a [PrinterException] when it can't.
  Future<PrinterConnection> open(UsbPrinterId printer);
}
