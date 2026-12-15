import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/web_services/scan_web_services.dart';
import 'package:dio/dio.dart';

/// [RecognitionRepo] over `POST /products/identify` (multipart).
final class RecognitionRepoImpl implements RecognitionRepo {
  new(this._api, {Future<MultipartFile> Function(String path)? readFile})
    : _readFile = readFile ?? _jpegFromFile;

  final ScanWebServices _api;
  final Future<MultipartFile> Function(String path) _readFile;

  static Future<MultipartFile> _jpegFromFile(String path) =>
      MultipartFile.fromFile(
        path,
        filename: 'photo.jpg',
        contentType: DioMediaType('image', 'jpeg'),
      );

  @override
  Future<ApiResult<List<RecognitionCandidate>>> recognize(
    CapturedImage image,
  ) async {
    final file = await ErrorHandler.guard(() => _readFile(image.path));
    if (file case Failure(:final error)) return Failure(error);
    final answer = await apiCall(() => _api.identify(file.dataOrNull!));
    return switch (answer) {
      Success(:final data) => Success(data.ranked()),
      Failure(:final error) => Failure(error),
    };
  }
}
