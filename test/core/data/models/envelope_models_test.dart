import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../helpers/api_fixtures.dart';

void main() {
  Map<String, Object?> asMap(Object? json) => json! as Map<String, Object?>;

  group('BaseResponse (the collection examples)', () {
    test('every example has exactly success, code, message, data', () {
      final fixtures = allApiFixtures();
      expect(fixtures, hasLength(151));
      for (final f in fixtures) {
        expect(f.response.keys.toSet(), {
          'success',
          'code',
          'message',
          'data',
        }, reason: f.name);
        final r = BaseResponse<Object?>.fromJson(f.response, (json) => json);
        expect(r.code, f.status, reason: '${f.name}: code is the HTTP status');
        expect(r.success, f.status < 400, reason: f.name);
        expect(r.message, isNotEmpty, reason: f.name);
      }
    });

    test('an object payload', () {
      final r = BaseResponse.fromJson(
        apiResponse('02_exchange_rate/current_rate__success_200'),
        asMap,
      );
      expect(r.data, {'usd_to_syp': 150, 'currency': 'SYP'});
    });

    test('a null payload (logout)', () {
      final r = BaseResponse<Object?>.fromJson(
        apiResponse('14_logout/logout__success_200'),
        (json) => json,
      );
      expect(r.success, isTrue);
      expect(r.data, isNull);
    });
  });

  group('PageData', () {
    test('items and pagination', () {
      final page = PageData.fromJson(
        asMap(apiData('07_customers/list_customers__success_200')),
        asMap,
      );
      expect(page.items, hasLength(4));
      expect(page.items.first['shop_name'], 'صيدلية النور');
      final p = page.pagination;
      expect(
        (p.currentPage, p.lastPage, p.perPage, p.total, p.hasMore),
        (1, 1, 15, 4, false),
      );
    });

    test('impossible pagination is invalid data', () {
      for (final bad in [
        {'current_page': 0, 'last_page': 1, 'per_page': 15, 'total': 0},
        {'current_page': 1, 'last_page': 1, 'per_page': 0, 'total': 0},
        {'current_page': 1, 'last_page': 1, 'per_page': 15, 'total': -1},
      ]) {
        expect(
          () => Pagination.fromJson(bad),
          throwsA(isA<InvalidDataException>()),
        );
      }
      expect(
        () => Pagination.fromJson(const {'current_page': 1}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('MoneyPair', () {
    test('reads both sides exactly as sent', () {
      final invoice = asMap(
        apiData('08_invoice_sale_flow/9_finalize_full_syp__success_200'),
      );
      final totals = asMap(invoice['totals']);
      final adjusted = MoneyPair.fromJson(asMap(totals['adjusted']));
      expect(adjusted.usd, MoneyValue.parse('57.8556', Currency.usd));
      expect(adjusted.syp, MoneyValue.parse(7710, Currency.syp));
      expect(adjusted.inCurrency(Currency.syp), adjusted.syp);
      expect(adjusted.inCurrency(Currency.usd), adjusted.usd);
    });

    test('round-trips to the same JSON numbers', () {
      final pair = MoneyPair.fromJson(const {'usd': 2.4, 'syp': 319});
      expect(pair.toJson(), {'usd': 2.4, 'syp': 319});
      expect(pair, MoneyPair.fromJson(const {'usd': '2.40', 'syp': 319.0}));
      expect(pair.toString(), 'MoneyPair(2.4 USD, 319 SYP)');
    });

    test('a bad amount names its field (ErrorHandler: unknown)', () {
      expect(
        () => MoneyPair.fromJson(const {'usd': 'x', 'syp': 1}),
        throwsA(
          isA<CheckedFromJsonException>()
              .having((e) => e.key, 'key', 'usd')
              .having((e) => e.innerError, 'cause', isFormatException),
        ),
      );
    });
  });
}
