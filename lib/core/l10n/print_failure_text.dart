import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';

/// What to tell the user when a print failed: what happened and what to do.
String printFailureText(AppLocalizations l10n, PrintFailure failure) =>
    switch (failure) {
      PrintFailure.permissionDenied => l10n.printErrorPermission,
      PrintFailure.printerNotFound => l10n.printErrorNotFound,
      PrintFailure.bluetoothOff => l10n.printErrorBluetoothOff,
      PrintFailure.noWifi => l10n.printErrorNoWifi,
      PrintFailure.timeout => l10n.printErrorTimeout,
      PrintFailure.printerBusy => l10n.printErrorBusy,
      PrintFailure.outOfPaper => l10n.printErrorNoPaper,
      PrintFailure.coverOpen => l10n.printErrorCoverOpen,
      PrintFailure.interrupted => l10n.printErrorInterrupted,
      PrintFailure.unknown => l10n.printErrorUnknown,
    };
