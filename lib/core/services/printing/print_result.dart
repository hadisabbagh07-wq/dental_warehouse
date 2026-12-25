import 'package:meta/meta.dart';

/// Why a print did not finish. Each has its own Arabic message.
enum PrintFailure {
  /// The user refused access to the printer (USB, Bluetooth).
  permissionDenied,

  /// Unplugged, unpaired or switched off.
  printerNotFound,
  bluetoothOff,

  /// The phone is not on a Wi-Fi network.
  noWifi,

  /// The printer did not answer in time.
  timeout,

  /// Another device is printing.
  printerBusy,
  outOfPaper,
  coverOpen,

  /// The connection broke after part of the receipt was sent.
  interrupted,

  /// Anything else, also when the printer reports no reason.
  unknown,
}

/// The outcome of a print. A printer never throws, and a failed print
/// never touches the invoice: it is already saved on the server.
@immutable
sealed class PrintResult {
  const new();
}

/// Every byte reached the printer. Not every printer confirms that the
/// paper came out.
final class PrintDone extends PrintResult {
  const new();

  @override
  bool operator ==(Object other) => other is PrintDone;

  @override
  int get hashCode => (PrintDone).hashCode;
}

final class PrintFailed extends PrintResult {
  const new(this.failure);

  final PrintFailure failure;

  @override
  bool operator ==(Object other) =>
      other is PrintFailed && other.failure == failure;

  @override
  int get hashCode => Object.hash(PrintFailed, failure);

  @override
  String toString() => 'PrintFailed(${failure.name})';
}
