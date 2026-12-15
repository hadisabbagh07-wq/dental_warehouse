import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo_impl.dart';
import 'package:dental_warehouse/features/scan/web_services/scan_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../products/repo/products_repo_contract_test.dart' show dioFor;

const _folder = '05_product_lookup_barcode_code_photo';

/// Stand-in for `POST /products/identify`: checks the multipart body and
/// answers in the collection's envelope like the fake repo would, so both
/// implementations meet one contract.
final class FakeLaravelIdentify implements HttpClientAdapter {
  bool offline = false;
  bool busy = false;

  /// Sent as the whole body instead of the normal answer.
  Object? body;
  int status = 200;
  final List<RequestOptions> requests = [];
  final _fake = FakeRecognitionRepo(latency: Duration.zero);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    if (body case final fixed?) return _json(status, fixed);
    if (busy) {
      return _json(
        503,
        apiResponse('$_folder/identify_by_photo_ai__gemini_busy_503'),
      );
    }
    final form = options.data as FormData;
    final image = form.files.where((f) => f.key == 'image').firstOrNull;
    if (image == null || image.value.length == 0) {
      return _json(
        422,
        apiResponse('$_folder/identify_by_photo_ai__no_image_422'),
      );
    }
    final result = await _fake.recognize(
      CapturedImage(path: image.value.filename!),
    );
    final found = result.dataOrNull!;
    return _json(200, {
      'success': true,
      'code': 200,
      'message': 'تم العثور على المنتج.',
      'data': {
        'found': found.isNotEmpty,
        'method': 'image',
        'reason': null,
        'candidates': <Object?>[],
        'matches': [
          for (final (i, c) in found.indexed)
            {'rank': i + 1, 'product_id': c.productId, 'confidence': c.score},
        ],
      },
    });
  }

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

typedef Harness = ({
  RecognitionRepo repo,
  void Function({required bool offline}) setOffline,
  void Function({required bool busy}) setBusy,
});

RecognitionRepoImpl _impl(FakeLaravelIdentify server) => RecognitionRepoImpl(
  ScanWebServices(dioFor(server)),
  // The photo path stands in for the file: an empty path is an empty
  // file, which the server refuses.
  readFile: (path) async => MultipartFile.fromBytes(
    path.isEmpty ? const [] : utf8.encode('jpeg'),
    filename: path,
  ),
);

void main() {
  runContract('FakeRecognitionRepo', () {
    final repo = FakeRecognitionRepo(latency: Duration.zero);
    return (
      repo: repo,
      setOffline: ({required offline}) => repo.offline = offline,
      setBusy: ({required busy}) => repo.busy = busy,
    );
  });

  runContract('RecognitionRepoImpl', () {
    final server = FakeLaravelIdentify();
    return (
      repo: _impl(server),
      setOffline: ({required offline}) => server.offline = offline,
      setBusy: ({required busy}) => server.busy = busy,
    );
  });

  group('FakeRecognitionRepo only', () {
    test('the device text steers the answer', () async {
      final found =
          (await FakeRecognitionRepo(latency: Duration.zero).recognize(
            const CapturedImage(
              path: '/photos/box-4.jpg',
              ocrText: 'REF CMP-102',
            ),
          )).dataOrNull!;
      expect(found.first.productId, 2);
    });
  });

  group('RecognitionRepoImpl only', () {
    late FakeLaravelIdentify server;
    late RecognitionRepoImpl repo;

    setUp(() {
      server = FakeLaravelIdentify();
      repo = _impl(server);
    });

    Future<ApiResult<List<RecognitionCandidate>>> identify() =>
        repo.recognize(const CapturedImage(path: '/p.jpg', ocrText: 'x'));

    test('posts multipart with only the image', () async {
      await identify();
      final request = server.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/products/identify');
      final form = request.data as FormData;
      expect(form.files.single.key, 'image');
      expect(form.fields, isEmpty);
      expect(request.headers.containsKey('Idempotency-Key'), isFalse);
    });

    test('never retried after a connection error or 503', () async {
      server.offline = true;
      await identify();
      expect(server.requests, hasLength(1));
      server
        ..offline = false
        ..busy = true;
      await identify();
      expect(server.requests, hasLength(2));
    });

    test('collection photo answer: the ranked matches', () async {
      server.body = apiResponse('$_folder/identify_by_photo_ai__success_200');
      final found = (await identify()).dataOrNull!;
      expect(found, [
        const RecognitionCandidate(
          productId: 1,
          score: .91,
          source: RecognitionSource.similarity,
          reason: 'العلبة والاسم مطابقان للمنتج',
        ),
      ]);
    });

    test('collection barcode answer parses (confidence 1)', () async {
      server.body = apiResponse('$_folder/identify_by_barcode__success_200');
      final found = (await identify()).dataOrNull!;
      expect(found.map((c) => c.productId), [1]);
      expect(found.single.score, 1);
    });

    test('found: false is an empty list', () async {
      server.body = {
        'success': true,
        'code': 200,
        'message': 'لم نتعرّف على المنتج.',
        'data': {'found': false, 'matches': <Object?>[]},
      };
      expect((await identify()).dataOrNull, isEmpty);
    });

    test('bad ids skipped, duplicates merged, clamped, 5 kept', () async {
      server.body = {
        'success': true,
        'code': 200,
        'message': '',
        'data': {
          'found': true,
          'matches': [
            {'product_id': 1, 'confidence': 0.4},
            {'product_id': -3, 'confidence': 0.9},
            {'product_id': 1, 'confidence': 0.7},
            {'product_id': 4, 'confidence': 3},
            {'product_id': 5, 'confidence': 0.2},
            {'product_id': 6, 'confidence': 0.3},
            {'product_id': 7, 'confidence': 0.1},
            {'product_id': 8, 'confidence': 0.05},
          ],
        },
      };
      final found = (await identify()).dataOrNull!;
      expect(found.map((c) => c.productId), [4, 1, 6, 5, 7]);
      expect(found.first.score, 1, reason: 'clamped');
      expect(found[1].score, .7, reason: 'best of the duplicates');
    });

    test('a malformed body is an error, never a crash', () async {
      server.body = {
        'success': true,
        'code': 200,
        'message': '',
        'data': {
          'found': true,
          'matches': [
            {'product_id': 'x', 'confidence': 0.9},
          ],
        },
      };
      expect((await identify()).errorOrNull, isNotNull);
    });

    test('collection 422 keeps the field errors', () async {
      server
        ..status = 422
        ..body = apiResponse('$_folder/identify_by_photo_ai__no_image_422');
      final error = (await identify()).errorOrNull!;
      expect(error.type, ApiErrorType.validation);
      expect(error.code, ApiCodes.validationFailed);
      expect(error.fieldErrors, contains('image'));
    });
  });
}

void runContract(String name, Harness Function() create) {
  group('$name contract', () {
    test('up to 5 candidates, best first, all similarity, 0..1', () async {
      final found = (await create().repo.recognize(
        const CapturedImage(path: '/photos/box-1.jpg'),
      )).dataOrNull!;
      expect(found, isNotEmpty);
      expect(found.length, lessThanOrEqualTo(5));
      expect(
        found.every((c) => c.source == RecognitionSource.similarity),
        isTrue,
      );
      expect(found.every((c) => c.score >= 0 && c.score <= 1), isTrue);
      final scores = [for (final c in found) c.score];
      expect(scores, [...scores]..sort((a, b) => b.compareTo(a)));
      expect({for (final c in found) c.productId}, hasLength(found.length));
    });

    test('the same photo gives the same answer', () async {
      final h = create();
      const photo = CapturedImage(path: '/photos/box-2.jpg');
      expect(
        (await h.repo.recognize(photo)).dataOrNull,
        (await h.repo.recognize(photo)).dataOrNull,
      );
    });

    test('without text it suggests active products with no barcode', () async {
      final found = (await create().repo.recognize(
        const CapturedImage(path: '/photos/box-3.jpg'),
      )).dataOrNull!;
      final unlabeled = {
        for (final p in fakeCatalog)
          if (p.barcode == null && p.isActive) p.id,
      };
      expect(found.every((c) => unlabeled.contains(c.productId)), isTrue);
    });

    test('an unusable photo is 422 validation_failed', () async {
      final error = (await create().repo.recognize(
        const CapturedImage(path: ''),
      )).errorOrNull!;
      expect(error.type, ApiErrorType.validation);
      expect(error.code, ApiCodes.validationFailed);
    });

    test('recognition down is 503 service_busy', () async {
      final h = create()..setBusy(busy: true);
      final error = (await h.repo.recognize(
        const CapturedImage(path: '/p.jpg'),
      )).errorOrNull!;
      expect(error.statusCode, 503);
      expect(error.code, ApiCodes.serviceBusy);
      expect(error.message, 'خدمة Gemini مضغوطة حالياً، حاول بعد قليل.');
    });

    test('offline is a network error', () async {
      final h = create()..setOffline(offline: true);
      expect(
        (await h.repo.recognize(const CapturedImage(path: '/p.jpg')))
            .errorOrNull
            ?.type,
        ApiErrorType.network,
      );
    });
  });
}
