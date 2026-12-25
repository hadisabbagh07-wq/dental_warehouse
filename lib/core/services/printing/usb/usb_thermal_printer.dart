import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:dental_warehouse/core/services/printing/thermal_printer.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';

/// An ESC/POS printer on a USB (OTG) cable: the counter's XP-Q838L.
final class UsbThermalPrinter extends ThermalPrinter {
  const new({
    required this.port,
    required this.printer,
    required super.renderer,
    required super.paper,
    required super.openDrawer,
  });

  final UsbPrinterPort port;
  final UsbPrinterId printer;

  @override
  Future<PrinterConnection> connect() => port.open(printer);
}
