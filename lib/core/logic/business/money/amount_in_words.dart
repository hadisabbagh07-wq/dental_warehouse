import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';

/// [value] written out in Arabic for a receipt:
/// `فقط ثلاثة آلاف ومائة وخمسون ليرة سورية لا غير`.
///
/// It reads the digits the receipt shows (SYP without decimals, USD with
/// two), so the words and the figures always agree. Good below 10^12.
String amountInWords(MoneyValue value) {
  final abs = value.units.abs();
  final words = switch (value.currency) {
    Currency.syp => _count(_shown(abs, MoneyValue.scale), _lira),
    Currency.usd => _dollars(_shown(abs, MoneyValue.scale ~/ 100)),
  };
  return 'فقط ${value.isNegative ? 'ناقص ' : ''}$words لا غير';
}

/// [abs] in steps of [step], half up: as `MoneyFormatter` shows it.
int _shown(int abs, int step) => (abs + step ~/ 2) ~/ step;

String _dollars(int cents) {
  final whole = cents ~/ 100;
  final rest = cents % 100;
  return [
    if (whole > 0 || rest == 0) _count(whole, _dollar),
    if (rest > 0) _count(rest, _cent),
  ].join(' و');
}

/// A counted noun in the four forms Arabic needs.
typedef _Noun = ({
  bool feminine,

  /// The whole phrase for 1 and 2.
  String one,
  String two,

  /// After 3 to 10.
  String few,

  /// After 11 to 99.
  String many,

  /// After hundreds, thousands and zero.
  String round,
});

const _Noun _lira = (
  feminine: true,
  one: 'ليرة سورية واحدة',
  two: 'ليرتان سوريتان',
  few: 'ليرات سورية',
  many: 'ليرة سورية',
  round: 'ليرة سورية',
);

const _Noun _dollar = (
  feminine: false,
  one: 'دولار أمريكي واحد',
  two: 'دولاران أمريكيان',
  few: 'دولارات أمريكية',
  many: 'دولاراً أمريكياً',
  round: 'دولار أمريكي',
);

const _Noun _cent = (
  feminine: false,
  one: 'سنت واحد',
  two: 'سنتان',
  few: 'سنتات',
  many: 'سنتاً',
  round: 'سنت',
);

/// The scales above hundreds. `dual` is used before more words, `construct`
/// right before the noun (ألفا ليرة); the same for `many` (ألفاً) and `one`.
const List<
  ({
    int size,
    String one,
    String dual,
    String construct,
    String few,
    String many,
  })
>
_scales = [
  (
    size: 1000000000,
    one: 'مليار',
    dual: 'ملياران',
    construct: 'مليارا',
    few: 'مليارات',
    many: 'ملياراً',
  ),
  (
    size: 1000000,
    one: 'مليون',
    dual: 'مليونان',
    construct: 'مليونا',
    few: 'ملايين',
    many: 'مليوناً',
  ),
  (
    size: 1000,
    one: 'ألف',
    dual: 'ألفان',
    construct: 'ألفا',
    few: 'آلاف',
    many: 'ألفاً',
  ),
];

String _count(int n, _Noun noun) {
  if (n == 0) return 'صفر ${noun.round}';
  if (n == 1) return noun.one;
  if (n == 2) return noun.two;

  final parts = <String>[];
  var rest = n;
  for (final scale in _scales) {
    final many = rest ~/ scale.size;
    rest %= scale.size;
    if (many == 0) continue;
    final last = rest == 0;
    final tail = many % 100;
    parts.add(switch (many) {
      1 => scale.one,
      2 => last ? scale.construct : scale.dual,
      _ when tail >= 3 && tail <= 10 =>
        '${_below1000(many, feminine: false)} ${scale.few}',
      _ when tail >= 11 && !last =>
        '${_below1000(many, feminine: false)} ${scale.many}',
      _ => '${_below1000(many, feminine: false)} ${scale.one}',
    });
  }
  if (rest > 0) parts.add(_below1000(rest, feminine: noun.feminine));

  final tail = n % 100;
  final form = switch (tail) {
    >= 3 && <= 10 => noun.few,
    >= 11 => noun.many,
    _ => noun.round,
  };
  return '${parts.join(' و')} $form';
}

/// 1 to 999, as said right before what it counts.
String _below1000(int n, {required bool feminine}) {
  final rest = n % 100;
  return [
    if (n == 200) 'مائتا' else if (n >= 100) _hundreds[n ~/ 100],
    if (rest > 0) _below100(rest, feminine: feminine),
  ].join(' و');
}

/// Three to ten take the opposite gender of what they count.
String _below100(int n, {required bool feminine}) {
  final units = feminine ? _feminineUnits : _masculineUnits;
  if (n <= 10) return units[n];
  if (n < 20) {
    final unit = switch (n) {
      11 => feminine ? 'إحدى' : 'أحد',
      12 => feminine ? 'اثنتا' : 'اثنا',
      _ => units[n - 10],
    };
    return '$unit ${feminine ? 'عشرة' : 'عشر'}';
  }
  final unit = switch (n % 10) {
    0 => null,
    1 when feminine => 'إحدى',
    8 when feminine => 'ثمانٍ',
    final digit => units[digit],
  };
  return [?unit, _tens[n ~/ 10]].join(' و');
}

const _masculineUnits = [
  '',
  'واحد',
  'اثنان',
  'ثلاثة',
  'أربعة',
  'خمسة',
  'ستة',
  'سبعة',
  'ثمانية',
  'تسعة',
  'عشرة',
];

const _feminineUnits = [
  '',
  'واحدة',
  'اثنتان',
  'ثلاث',
  'أربع',
  'خمس',
  'ست',
  'سبع',
  'ثماني',
  'تسع',
  'عشر',
];

const _tens = [
  '',
  '',
  'عشرون',
  'ثلاثون',
  'أربعون',
  'خمسون',
  'ستون',
  'سبعون',
  'ثمانون',
  'تسعون',
];

const _hundreds = [
  '',
  'مائة',
  'مائتان',
  'ثلاثمائة',
  'أربعمائة',
  'خمسمائة',
  'ستمائة',
  'سبعمائة',
  'ثمانمائة',
  'تسعمائة',
];
