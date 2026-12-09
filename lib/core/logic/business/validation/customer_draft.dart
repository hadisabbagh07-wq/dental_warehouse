import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:meta/meta.dart';

/// Error codes for [CustomerDraft.validate]; the UI maps them to Arabic
/// copy.
abstract final class CustomerDraftError {
  static const nameRequired = 'name_required';
  static const typeRequired = 'type_required';
  static const phoneRequired = 'phone_required';
  static const phoneInvalid = 'phone_invalid';
}

/// A customer's basic data, validated and cleaned, ready to create or
/// update. Every role with `Permission.manageCustomers` can send it.
@immutable
final class CustomerDraft {
  const new _({
    required this.name,
    required this.type,
    required this.phone,
    this.phone2,
    this.address,
    this.organization,
    this.notes,
  });

  static const nameField = 'name';
  static const typeField = 'type';
  static const phoneField = 'phone';
  static const phone2Field = 'phone2';
  static const addressField = 'address';
  static const organizationField = 'organization';
  static const notesField = 'notes';

  final String name;
  final CustomerType type;

  /// Digits only, with an optional leading `+`.
  final String phone;
  final String? phone2;
  final String? address;
  final String? organization;
  final String? notes;

  static final _phonePattern = RegExp(r'^\+?[0-9]{7,15}$');
  static final _separators = RegExp(r'[\s\-()]');

  /// Trims every field, turns blank optional fields into `null`, and
  /// normalises phones (Arabic-Indic digits, spaces and dashes).
  static Validated<CustomerDraft> validate({
    required String name,
    required CustomerType? type,
    required String phone,
    String phone2 = '',
    String address = '',
    String organization = '',
    String notes = '',
  }) {
    final cleanName = name.trim();
    final cleanPhone = normalizePhone(phone);
    final cleanPhone2 = normalizePhone(phone2);
    final errors = <String, List<String>>{
      if (cleanName.isEmpty) nameField: [CustomerDraftError.nameRequired],
      if (type == null) typeField: [CustomerDraftError.typeRequired],
      if (cleanPhone.isEmpty)
        phoneField: [CustomerDraftError.phoneRequired]
      else if (!_phonePattern.hasMatch(cleanPhone))
        phoneField: [CustomerDraftError.phoneInvalid],
      if (cleanPhone2.isNotEmpty && !_phonePattern.hasMatch(cleanPhone2))
        phone2Field: [CustomerDraftError.phoneInvalid],
    };
    if (errors.isNotEmpty || type == null) {
      return Invalid(errors);
    }
    return Valid(
      CustomerDraft._(
        name: cleanName,
        type: type,
        phone: cleanPhone,
        phone2: _orNull(cleanPhone2),
        address: _orNull(address.trim()),
        organization: _orNull(organization.trim()),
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
