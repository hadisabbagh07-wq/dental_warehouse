import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads the printed text on a photo, on the device. An interface so
/// tests run without ML Kit.
abstract interface class PhotoTextReader {
  /// All the text found on the photo at [path], lines joined by new
  /// lines; empty when there is none. Throws when the reader fails.
  Future<String> read(String path);
}

/// [PhotoTextReader] over ML Kit, Latin script only (Phase 5 decision
/// D4: product names, brands and SKUs on dental boxes are in Latin
/// letters). Runs fully on the device; nothing is uploaded.
final class MlKitTextReader implements PhotoTextReader {
  new();

  TextRecognizer? _recognizer;

  @override
  Future<String> read(String path) async {
    final recognizer = _recognizer ??= TextRecognizer();
    final text = await recognizer.processImage(InputImage.fromFilePath(path));
    return text.text;
  }

  /// Frees the native recognizer (DI dispose).
  Future<void> close() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
