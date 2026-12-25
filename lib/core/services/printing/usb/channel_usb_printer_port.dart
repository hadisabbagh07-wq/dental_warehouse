import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:flutter/services.dart';

/// [UsbPrinterPort] over `UsbPrinterChannel.kt`.
final class ChannelUsbPrinterPort implements UsbPrinterPort {
  const new();

  static const methods = MethodChannel('dental_warehouse/usb_printer');
  static const events = EventChannel('dental_warehouse/usb_printer/changes');

  @override
  Stream<void> get changes => events.receiveBroadcastStream();

  @override
  Future<List<UsbPrinterId>> printers() async {
    try {
      final found =
          await methods.invokeListMethod<Map<Object?, Object?>>('devices') ??
          const [];
      return [
        for (final device in found)
          if (device case {
            'vendorId': final int vendorId,
            'productId': final int productId,
          })
            UsbPrinterId(
              vendorId: vendorId,
              productId: productId,
              name: _name(device['name']),
            ),
      ];
    } on MissingPluginException {
      // Not Android: no USB printing.
      return const [];
    }
  }

  static String? _name(Object? raw) {
    final name = raw is String ? raw.trim() : '';
    return name.isEmpty ? null : name;
  }

  @override
  Future<PrinterConnection> open(UsbPrinterId printer) async {
    await _call<void>('open', {
      'vendorId': printer.vendorId,
      'productId': printer.productId,
    });
    return _UsbConnection();
  }

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await methods.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw PrinterException(_failure(error.code));
    } on MissingPluginException {
      throw const PrinterException(PrintFailure.printerNotFound);
    }
  }

  static PrintFailure _failure(String code) => switch (code) {
    'not_found' || 'disconnected' => PrintFailure.printerNotFound,
    'permission_denied' => PrintFailure.permissionDenied,
    'busy' => PrintFailure.printerBusy,
    'timeout' => PrintFailure.timeout,
    _ => PrintFailure.unknown,
  };
}

final class _UsbConnection implements PrinterConnection {
  /// How long to wait for a `DLE EOT` answer. A printer that answers does so
  /// in a few milliseconds.
  static const _answerMs = 300;

  /// Set once the printer left a question unanswered, to not wait again.
  var _silent = false;

  @override
  Future<void> write(Uint8List bytes) =>
      ChannelUsbPrinterPort._call<void>('write', bytes);

  @override
  Future<PrinterProblem> problem() async {
    // First: it is answered even while the printer takes no more data.
    final port = await ChannelUsbPrinterPort._call<int>('portStatus') ?? -1;
    final problem = PrinterStatus.usbPort(port);
    if (problem != PrinterProblem.ok) return problem;
    final offline = await _ask(PrinterStatus.askOffline, PrinterStatus.offline);
    if (offline != PrinterProblem.ok) return offline;
    return await _ask(PrinterStatus.askPaper, PrinterStatus.paper);
  }

  Future<PrinterProblem> _ask(
    List<int> question,
    PrinterProblem? Function(int byte) meaning,
  ) async {
    if (_silent) return PrinterProblem.ok;
    await write(Uint8List.fromList(question));
    final answer = await ChannelUsbPrinterPort._call<Uint8List>(
      'read',
      _answerMs,
    );
    // The last byte: an older answer may still be in front of it.
    final problem = answer == null || answer.isEmpty
        ? null
        : meaning(answer.last);
    if (problem == null) _silent = true;
    return problem ?? PrinterProblem.ok;
  }

  @override
  Future<void> close() => ChannelUsbPrinterPort._call<void>('close');
}
