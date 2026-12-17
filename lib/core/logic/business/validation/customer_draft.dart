import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:meta/meta.dart';

/// Error codes for [CustomerDraft.validate]; the UI maps them to Arabic
/// copy.
abstract final class CustomerDraftError {
  static const nameRequired = 'name_required';
  static const priceTierRequired = 'price_tier_required';
  static const phoneRequired = 'phone_required';
  static const phoneInvalid = 'phone_invalid';
}

/// A customer's basic data, validated and cleaned, ready to create or
/// update. Every role with `Permission.manageCustomers` can send it.
@immutable
final class CustomerDraft {
  const new _({
    required this.name,
    required this.priceTier,
    required this.phone,
    this.shopName,
    this.address,
    this.notes,
  });

  /// Field names are the Laravel keys, so server field errors land on
  /// the same fields.
  static const nameField = 'name';
  static const priceTierField = 'price_tier';
  static const phoneField = 'phone';
  static const shopNameField = 'shop_name';
  static const addressField = 'address';
  static const notesField = 'notes';

  final String name;

  /// The price the customer pays by default (`first | second`).
  final PriceTier priceTier;

  /// Digits only, with an optional leading `+`.
  final String phone;
  final String? shopName;
  final String? address;
  final String? notes;

  static final _phonePattern = RegExp(r'^\+?[0-9]{7,15}$');
  static final _separators = RegExp(r'[\s\-()]');

  /// Trims every field, turns blank optional fields into `null`, and
  /// normalises phones (Arabic-Indic digits, spaces and dashes).
  static Validated<CustomerDraft> validate({
    required String name,
    required PriceTier? priceTier,
    required String phone,
    String shopName = '',
    String address = '',
    String notes = '',
  }) {
    final cleanName = name.trim();
    final cleanPhone = normalizePhone(phone);
    final errors = <String, List<String>>{
      if (cleanName.isEmpty) nameField: [CustomerDraftError.nameRequired],
      if (priceTier == null)
        priceTierField: [CustomerDraftError.priceTierRequired],
      if (cleanPhone.isEmpty)
        phoneField: [CustomerDraftError.phoneRequired]
      else if (!_phonePattern.hasMatch(cleanPhone))
        phoneField: [CustomerDraftError.phoneInvalid],
    };
    if (errors.isNotEmpty || priceTier == null) {
      return Invalid(errors);
    }
    return Valid(
      CustomerDraft._(
        name: cleanName,
        priceTier: priceTier,
        phone: cleanPhone,
        shopName: _orNull(shopName.trim()),
        address: _orNull(address.trim()),
        notes: _orNull(notes.trim()),
      ),
    );
  }

  /// Arabic-Indic digits to ASCII, separators removed.
  static String normalizePhone(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.trim().runes) {
      // U+0660..U+0669 are Arabic-Indic digits, U+06F0..U+06F9 Persian.
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(rune - 0x0660 + 0x30);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(rune - 0x06F0 + 0x30);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().replaceAll(_separators, '');
  }

  static String? _orNull(String value) => value.isEmpty ? null : value;
}
