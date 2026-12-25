/// What a printer says is wrong with it. [ok] also stands for "it did not
/// say": many printers answer no status question at all.
enum PrinterProblem { ok, outOfPaper, coverOpen }

/// The two ways an ESC/POS printer reports its state, and what the answers
/// mean. Bits from Epson's reference for `DLE EOT` and from the USB printer
/// class for the port status.
abstract final class PrinterStatus {
  /// `DLE EOT 2`: why the printer is offline. Answered at once, also in the
  /// middle of a print.
  static const askOffline = [0x10, 0x04, 2];

  /// `DLE EOT 4`: the paper sensor.
  static const askPaper = [0x10, 0x04, 4];

  /// The answer to [askOffline]; null when [byte] is not a status byte.
  static PrinterProblem? offline(int byte) {
    if (!_isStatus(byte)) return null;
    if (byte & 0x04 != 0) return PrinterProblem.coverOpen;
    if (byte & 0x20 != 0) return PrinterProblem.outOfPaper;
    return PrinterProblem.ok;
  }

  /// The answer to [askPaper]; null when [byte] is not a status byte.
  /// "Paper almost out" (0x0C) is no problem yet.
  static PrinterProblem? paper(int byte) {
    if (!_isStatus(byte)) return null;
    return byte & 0x60 != 0 ? PrinterProblem.outOfPaper : PrinterProblem.ok;
  }

  /// The USB port status. It only knows about paper; a negative [status]
  /// means the printer does not support the question.
  static PrinterProblem usbPort(int status) => status >= 0 && status & 0x20 != 0
      ? PrinterProblem.outOfPaper
      : PrinterProblem.ok;

  /// Every `DLE EOT` answer has bits 1 and 4 set, and bits 0 and 7 clear.
  static bool _isStatus(int byte) => byte & 0x93 == 0x12;
}
