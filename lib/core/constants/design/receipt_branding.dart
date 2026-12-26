/// Everything about the shop that prints on a receipt. This file is the
/// one place to change it; an empty text is left out.
final class ReceiptBranding {
  const new({
    required this.name,
    this.showMark = false,
    this.tagline = '',
    this.phone = '',
    this.registrations = const [],
    this.address = '',
    this.returnPolicy = '',
    this.signature = '',
  });

  /// Large, at the top.
  final String name;

  /// The Sahli mark, small, above [name].
  final bool showMark;

  /// Small, under [name].
  final String tagline;
  final String phone;

  /// Tax number, commercial register: one line, with "·" between them.
  final List<String> registrations;
  final String address;

  /// Above the QR code.
  final String returnPolicy;

  /// The last line.
  final String signature;

  static const shop = ReceiptBranding(
    name: 'ساحلي للخدمات الطبية',
    showMark: true,
    tagline: 'تجهيزات طبية ولوازم أطباء أسنان ومخابر',
    phone: '0982629908',
    registrations: ['الرقم الضريبي 104010572377', 'سجل تجاري 88913'],
    address: 'دمشق - جرمانا - بلدية قديمة - خلف المحكمة',
    returnPolicy: 'التبديل أو الترجيع خلال 48 ساعة وشكراً',
    signature: 'SAHLI',
  );
}
