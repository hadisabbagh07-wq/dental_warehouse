import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/recognition/product_recognizer.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_candidate.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo_impl.dart';
import 'package:dental_warehouse/features/scan/web_services/scan_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../products/repo/products_repo_contract_test.dart' show dioFor;

/// Stand-in for `POST /products/recognize`: checks the multipart body and
/// answers like the fake repo would, so both implementations meet one
/// contract.
final class FakeLaravelRecognize implements HttpClientAdapter {
  bool offline = false;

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
    final form = options.data as FormData;
    final image = form.files.where((f) => f.key == 'image').firstOrNull;
    if (image == null || image.value.length == 0) {
      return _json(422, {
        'message': 'الصورة غير صالحة',
        'code': 'unreadable_image',
      });
    }
    final hint = form.fields.where((f) => f.key == 'ocr_text').firstOrNull;
    final result = await _fake.recognize(
      CapturedImage(path: image.value.filename!, ocrText: hint?.value),
    );
    final found = result.dataOrNull!;
    return _json(200, {
      'candidates': [
        for (final c in found)
          {'product_id': c.productId, 'score': c.score, 'reason': c.reason},
      ],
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
});

void main() {
  runContract('FakeRecognitionRepo', () {
    final repo = FakeRecognitionRepo(latency: Duration.zero);
    return (
      repo: repo,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runContract('RecognitionRepoImpl', () {
    final server = FakeLaravelRecognize();
    final repo = RecognitionRepoImpl(
      ScanWebServices(dioFor(server)),
      // The photo path stands in for the file: an empty path is an empty
      // file, which the server refuses.
      readFile: (path) async => MultipartFile.fromBytes(
        path.isEmpty ? const [] : utf8.encode('jpeg'),
        filename: path,
      ),
    );
    return (
      repo: repo,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  group('RecognitionRepoImpl only', () {
    late FakeLaravelRecognize server;
    late RecognitionRepoImpl repo;

    setUp(() {
      server = FakeLaravelRecognize();
      repo = RecognitionRepoImpl(
        ScanWebServices(dioFor(server)),
        readFile: (path) async =>
            MultipartFile.fromBytes(utf8.encode('jpeg'), filename: 'photo.jpg'),
      );
    });

    test('posts multipart with the image and the trimmed hint', () async {
      await repo.recognize(
        const CapturedImage(path: '/p.jpg', ocrText: '  Septanest '),
      );
      final request = server.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/products/recognize');
      final form = request.data as FormData;
      expect(form.files.single.key, 'image');
      expect(form.fields, [
        isA<MapEntry<String, String>>()
            .having((e) => e.key, 'key', 'ocr_text')
            .having((e) => e.value, 'value', 'Septanest'),
      ]);
      expect(request.headers.containsKey('Idempotency-Key'), isFalse);
    });

    test('a blank hint is not sent', () async {
      await repo.recognize(const CapturedImage(path: '/p.jpg', ocrText: ' '));
      expect((server.requests.single.data as FormData).fields, isEmpty);
    });

    test('never retried after a connection error', () async {
      server.offline = true;
      await repo.recognize(const CapturedImage(path: '/p.jpg'));
      expect(server.requests, hasLength(1));
    });

    test('bad entries are skipped, duplicates merged, 5 kept', () async {
      server.body = {
        'candidates': [
          {'product_id': 1, 'score': 0.4},
          {'product_id': 'x', 'score': 0.9},
          {'product_id': 2, 'score': 'high'},
          {'product_id': -3, 'score': 0.9},
          {'product_id': 1, 'score': 0.7},
          {'product_id': 4, 'score': 3},
          {'product_id': 5, 'score': 0.2},
          {'product_id': 6, 'score': 0.3},
          {'product_id': 7, 'score': 0.1},
          {'product_id': 8, 'score': 0.05},
          'nonsense',
        ],
      };
      final found = (await repo.recognize(const CapturedImage(path: '/p.jpg')))
          .dataOrNull!;
      expect(found.map((c) => c.productId), [4, 1, 6, 5, 7]);
      expect(found.first.score, 1, reason: 'clamped');
      expect(found[1].score, .7, reason: 'best of the duplicates');
    });

    test('a body without candidates is an error, never a crash', () async {
      server.body = {'results': <Object?>[]};
      expect(
        (await repo.recognize(const CapturedImage(path: '/p.jpg')))
            .errorOrNull
            ?.type,
        ApiErrorType.unknown,
      );
    });

    test('server error is returned as is', () async {
      server
        ..status = 500
        ..body = {'message': '!'};
      expect(
        (await repo.recognize(const CapturedImage(path: '/p.jpg')))
            .errorOrNull
            ?.type,
        ApiErrorType.server,
      );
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

    test('without a hint it suggests products that have no barcode', () async {
      final found = (await create().repo.recognize(
        const CapturedImage(path: '/photos/box-3.jpg'),
      )).dataOrNull!;
      final unlabeled = {
        for (final p in fakeProducts)
          if (p.barcode == null) p.id.value,
      };
      expect(found.every((c) => unlabeled.contains(c.productId)), isTrue);
    });

    test('the OCR hint steers the answer', () async {
      final found = (await create().repo.recognize(
        const CapturedImage(path: '/photos/box-4.jpg', ocrText: 'REF CMP-102'),
      )).dataOrNull!;
      expect(found.first.productId, 2);
    });

    test('an unusable photo is validation / unreadable_image', () async {
      final error = (await create().repo.recognize(
        const CapturedImage(path: ''),
      )).errorOrNull!;
      expect(error.type, ApiErrorType.validation);
      expect(error.code, RecognitionErrors.unreadableImage);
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
