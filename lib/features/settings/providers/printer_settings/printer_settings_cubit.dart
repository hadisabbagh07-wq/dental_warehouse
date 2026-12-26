import 'dart:async';

import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_state.dart';

/// The printer of this device: which one, its paper, the cash drawer, and a
/// test page. Every choice is saved at once.
class PrinterSettingsCubit extends Cubit<PrinterSettingsState> {
  new(this._store, this._port, this._printer)
    : super(PrinterSettingsState(settings: _store.read())) {
    _changes = _port.changes.listen((_) => unawaited(refresh()));
  }

  final PrinterSettingsStore _store;
  final UsbPrinterPort _port;
  final InvoicePrinter _printer;
  late final StreamSubscription<void> _changes;

  /// Looks at the USB port again. Also runs when a cable goes in or out.
  Future<void> refresh() async {
    final printers = await _port.printers();
    if (isClosed) return;
    emit(state.copyWith(printers: printers));
  }

  Future<void> choose(UsbPrinterId printer) =>
      _save(state.settings.copyWith(usb: printer));

  Future<void> setPaper(PaperWidth paper) =>
      _save(state.settings.copyWith(paper: paper));

  Future<void> setOpenDrawer({required bool on}) =>
      _save(state.settings.copyWith(openDrawer: on));

  /// A result shown for the old settings says nothing about the new ones.
  Future<void> _save(PrinterSettings settings) async {
    emit(state.copyWith(settings: settings, result: null));
    await _store.save(settings);
  }

  Future<void> printTestPage() async {
    if (state.printing) return;
    emit(state.copyWith(printing: true, result: null));
    final result = await _printer.print(const TestPagePrintJob());
    if (isClosed) return;
    emit(state.copyWith(printing: false, result: result));
  }

  @override
  Future<void> close() async {
    await _changes.cancel();
    await super.close();
  }
}
