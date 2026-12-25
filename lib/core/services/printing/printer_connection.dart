import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';

/// An open line to a printer: bytes only, it knows nothing about receipts.
/// Every method may throw a [PrinterException].
abstract interface class PrinterConnection {
  /// Returns once the printer took all of [bytes].
  Future<void> write(Uint8List bytes);

  /// What is wrong with the printer now. A printer that does not answer is
  /// [PrinterProblem.ok].
  Future<PrinterProblem> problem();

  Future<void> close();
}

/// Why a [PrinterConnection] could not be opened or broke.
final class PrinterException implements Exception {
  const new(this.failure);

  final PrintFailure failure;

  @override
  String toString() => 'PrinterException(${failure.name})';
}
