import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'printer_settings_state.freezed.dart';

/// "الطابعة" as the screen shows it.
@freezed
abstract class PrinterSettingsState with _$PrinterSettingsState {
  const factory({
    required PrinterSettings settings,

    /// The printers plugged in now; null while looking for the first time.
    List<UsbPrinterId>? printers,

    /// A test page is on its way.
    @Default(false) bool printing,

    /// How the last test page went; null before one.
    PrintResult? result,
  }) = _PrinterSettingsState;

  const new _();

  bool isConnected(UsbPrinterId printer) =>
      printers?.contains(printer) ?? false;

  /// What to list: the printers plugged in, then the chosen one when it is
  /// not among them.
  List<UsbPrinterId> get listed => [
    ...?printers,
    if (settings.usb case final usb? when !isConnected(usb)) usb,
  ];
}
