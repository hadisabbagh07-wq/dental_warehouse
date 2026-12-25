import 'package:dental_warehouse/core/logic/business/printing/printer_status.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_connection.dart';
import 'package:dental_warehouse/core/services/printing/usb/channel_usb_printer_port.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/print_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const port = ChannelUsbPrinterPort();
  late List<MethodCall> calls;

  void android(Object? Function(MethodCall call) answer) {
    calls = [];
    messenger.setMockMethodCallHandler(ChannelUsbPrinterPort.methods, (
      call,
    ) async {
      calls.add(call);
      return answer(call);
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        ChannelUsbPrinterPort.methods,
        null,
      ),
    );
  }

  Matcher failsWith(PrintFailure failure) => throwsA(
    isA<PrinterException>().having((e) => e.failure, 'failure', failure),
  );

  group('printers', () {
    test('reads ids and names; a blank name is no name', () async {
      android(
        (_) => [
          {'vendorId': 1, 'productId': 2, 'name': ' XP-Q838L '},
          {'vendorId': 3, 'productId': 4, 'name': ''},
          {'vendorId': 5, 'productId': 6, 'name': null},
          {'vendorId': 'broken'},
        ],
      );
      final found = await port.printers();
      expect(found, const [
        UsbPrinterId(vendorId: 1, productId: 2),
        UsbPrinterId(vendorId: 3, productId: 4),
        UsbPrinterId(vendorId: 5, productId: 6),
      ]);
      expect([for (final p in found) p.name], ['XP-Q838L', null, null]);
    });

    test('none on a phone without the Android part', () async {
      expect(await port.printers(), isEmpty);
    });
  });

  group('open', () {
    test('asks for that printer', () async {
      android((_) => null);
      await port.open(counterPrinter);
      expect(calls.single.method, 'open');
      expect(calls.single.arguments, {
        'vendorId': counterPrinter.vendorId,
        'productId': counterPrinter.productId,
      });
    });

    for (final (code, failure) in [
      ('not_found', PrintFailure.printerNotFound),
      ('disconnected', PrintFailure.printerNotFound),
      ('permission_denied', PrintFailure.permissionDenied),
      ('busy', PrintFailure.printerBusy),
      ('timeout', PrintFailure.timeout),
      ('something new', PrintFailure.unknown),
    ]) {
      test('$code is ${failure.name}', () async {
        android((_) => throw PlatformException(code: code));
        await expectLater(port.open(counterPrinter), failsWith(failure));
      });
    }

    test('without the Android part there is no printer', () async {
      await expectLater(
        port.open(counterPrinter),
        failsWith(PrintFailure.printerNotFound),
      );
    });
  });

  group('problem', () {
    /// A printer that answers `DLE EOT` questions with [answers] in turn.
    Future<PrinterConnection> connect({
      int portStatus = -1,
      List<List<int>> answers = const [],
    }) async {
      final left = [...answers];
      android(
        (call) => switch (call.method) {
          'portStatus' => portStatus,
          'read' => Uint8List.fromList(left.isEmpty ? [] : left.removeAt(0)),
          _ => null,
        },
      );
      return await port.open(counterPrinter);
    }

    List<String> asked() => [for (final call in calls) call.method];

    test('the USB port status alone can say "no paper"', () async {
      final line = await connect(portStatus: 0x38);
      expect(await line.problem(), PrinterProblem.outOfPaper);
      expect(asked(), ['open', 'portStatus']);
    });

    test('asks for the cover, then for the paper', () async {
      final line = await connect(
        answers: [
          [0x12],
          [0x72],
        ],
      );
      expect(await line.problem(), PrinterProblem.outOfPaper);
      expect(
        [
          for (final call in calls)
            if (call.method == 'write') call.arguments,
        ],
        [PrinterStatus.askOffline, PrinterStatus.askPaper],
      );
    });

    test('an open cover', () async {
      final line = await connect(
        answers: [
          [0x16],
        ],
      );
      expect(await line.problem(), PrinterProblem.coverOpen);
    });

    test('the newest answer counts', () async {
      final line = await connect(
        answers: [
          [0x16, 0x12],
          [0x12],
        ],
      );
      expect(await line.problem(), PrinterProblem.ok);
    });

    test('a silent printer is asked once, then left alone', () async {
      final line = await connect();
      expect(await line.problem(), PrinterProblem.ok);
      expect(await line.problem(), PrinterProblem.ok);
      expect(asked().where((m) => m == 'read'), hasLength(1));
    });
  });

  test('write and close go through as they are', () async {
    android((_) => null);
    final line = await port.open(counterPrinter);
    await line.write(Uint8List.fromList([1, 2, 3]));
    await line.close();
    expect(calls[1].arguments, [1, 2, 3]);
    expect(calls.last.method, 'close');
  });
}
